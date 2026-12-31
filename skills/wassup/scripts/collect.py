#!/usr/bin/env python3
"""Collect the staff-config Jira user's active-sprint work as JSON, grouped by Story.

Rows come from three sources:
- my_task: the owner's issues in the active sprint, grouped under their Story.
- pm_story: open Stories in the active sprint assigned to jira.team.pm that have a
  Task assigned to the owner (any sprint) or @mention the owner.
- groom_story: open Stories in the board's jira.ticket_defaults.sprint (the grooming
  sprint) assigned to the owner, or assigned to jira.team.pm with a Task assigned to
  the owner (any sprint) or an @mention of the owner.

Each Story row lists every linked Task, from any sprint and any assignee.

Usage: collect.py [--board 406] [--config ~/.config/steven-stack/staff-config.toml]

Run outside the sandbox: acli and gh need the user's login credentials.
"""

import argparse
import json
import os
import subprocess
import sys
import tomllib
from concurrent.futures import ThreadPoolExecutor

DEFAULT_CONFIG = "~/.config/steven-stack/staff-config.toml"
VIEW_FIELDS = "summary,description,status,issuetype,assignee,parent,issuelinks,comment,updated"
# (comments kept, characters per comment) by how much a row's judgment depends on the issue.
COMMENT_BUDGET = {"story": (4, 1200), "mine": (4, 800), "mine_closed": (1, 300), "other": (2, 300)}
WORKERS = 8


def run(cmd):
    result = subprocess.run(cmd, capture_output=True, text=True)
    if result.returncode != 0:
        raise RuntimeError(f"{' '.join(cmd[:4])} failed: {result.stderr.strip() or result.stdout.strip()}")
    return result.stdout


def acli_json(*args):
    return json.loads(run(["acli", "jira", *args, "--json"]))


def view(key):
    return acli_json("workitem", "view", key, "--fields", VIEW_FIELDS)


def adf_text(node):
    if isinstance(node, dict):
        if node.get("type") == "text":
            return node.get("text", "")
        if node.get("type") == "mention":
            return node.get("attrs", {}).get("text", "")
        return " ".join(p for p in (adf_text(c) for c in node.get("content", [])) if p)
    if isinstance(node, list):
        return " ".join(adf_text(n) for n in node)
    return str(node or "")


def local_name(value):
    return (value or "").split("@")[0].strip().lower()


class Roles:
    """Map Jira people to owner / pm / be / qa / other using staff-config."""

    def __init__(self, config):
        jira = config.get("jira", {})
        self.by_name = {local_name(jira.get("user")): "owner"}
        for role, names in jira.get("team", {}).items():
            for name in names:
                self.by_name.setdefault(local_name(name), role)

    def of(self, person):
        person = person or {}
        for candidate in (person.get("emailAddress"), person.get("displayName")):
            role = self.by_name.get(local_name(candidate).replace(" ", "."))
            if role:
                return role
        return "other"


def summarize_comments(fields, roles, limit, chars):
    comments = (fields.get("comment") or {}).get("comments", [])
    return {
        "total": len(comments),
        "recent": [
            {
                "author": (c.get("author") or {}).get("displayName"),
                "role": roles.of(c.get("author")),
                "created": c.get("created"),
                "updated": c.get("updated"),
                "text": " ".join(adf_text(c.get("body")).split())[:chars],
            }
            for c in comments[-limit:]
        ],
    }


def mentions(node, account_id):
    if isinstance(node, dict):
        if node.get("type") == "mention" and node.get("attrs", {}).get("id") == account_id:
            return True
        return any(mentions(c, account_id) for c in node.get("content", []))
    if isinstance(node, list):
        return any(mentions(n, account_id) for n in node)
    return False


def mentions_owner(issue, account_id):
    f = issue["fields"]
    comments = (f.get("comment") or {}).get("comments", [])
    return mentions(f.get("description"), account_id) or any(mentions(c.get("body"), account_id) for c in comments)


def search_keys(jql):
    # acli returns null rows when --paginate is combined with a single field.
    return [i["key"] for i in acli_json("workitem", "search", "--jql", jql,
                                        "--fields", "key,summary", "--paginate") if i]


def linked_task_keys(story_key):
    return search_keys(f'(issue in linkedIssues("{story_key}") OR parent = {story_key}) '
                       "AND issuetype != Story ORDER BY key")


def story_keys_for(issue):
    """Stories a Task belongs to: its Story parent, else Stories linked to it."""
    f = issue["fields"]
    parent = f.get("parent") or {}
    if (parent.get("fields", {}).get("issuetype") or {}).get("name") == "Story":
        return [parent["key"]]
    keys = []
    for link in f.get("issuelinks", []):
        other = link.get("outwardIssue") or link.get("inwardIssue") or {}
        if (other.get("fields", {}).get("issuetype") or {}).get("name") == "Story":
            keys.append(other["key"])
    return keys


def search_prs(key, author):
    if not author:
        return []
    try:
        out = run(["gh", "search", "prs", key, "--author", author, "--limit", "10",
                   "--json", "number,title,state,isDraft,url,repository,updatedAt"])
    except RuntimeError:
        return []
    return [
        {
            "repo": pr["repository"]["nameWithOwner"],
            "number": pr["number"],
            "title": pr["title"],
            "state": "draft" if pr["isDraft"] and pr["state"] == "open" else pr["state"],
            "url": pr["url"],
            "updated": pr["updatedAt"],
        }
        for pr in json.loads(out)
        if key in pr["title"]
    ]


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--board", type=int, default=406)
    parser.add_argument("--config", default=DEFAULT_CONFIG)
    args = parser.parse_args()

    with open(os.path.expanduser(args.config), "rb") as fh:
        config = tomllib.load(fh)
    jira = config.get("jira", {})
    jira_user = jira.get("user", "")
    github_user = config.get("github", {}).get("user", "")
    if not jira_user:
        sys.exit("staff-config has no jira.user")
    roles = Roles(config)
    site = jira.get("site") or "appier.atlassian.net"

    auth = run(["acli", "jira", "auth", "status"])
    auth_email = next((line.split(":", 1)[1].strip() for line in auth.splitlines()
                       if line.strip().startswith("Email:")), "")
    if local_name(auth_email) != local_name(jira_user):
        sys.exit(f"acli is signed in as {auth_email or 'unknown'}, not staff-config jira.user {jira_user}")
    domain = auth_email.split("@")[1] if "@" in auth_email else ""
    pm_emails = [n if "@" in n else f"{n}@{domain}" for n in jira.get("team", {}).get("pm", [])]

    board_sprints = acli_json("board", "list-sprints", "--id", str(args.board),
                              "--state", "active,future").get("sprints", [])
    sprints = [s for s in board_sprints if s.get("state") == "active"]
    groom_name = jira.get("ticket_defaults", {}).get("sprint", "")
    groom_sprint = next((s for s in board_sprints if groom_name and s.get("name") == groom_name), None)
    if not sprints:
        sys.exit(f"board {args.board} has no active sprint")
    sprint_ids = ",".join(str(s["id"]) for s in sprints)

    mine = search_keys(f"sprint in ({sprint_ids}) AND assignee = currentUser() ORDER BY key")
    pm_stories = []
    if pm_emails:
        assignees = ",".join(f'"{e}"' for e in pm_emails)
        pm_stories = search_keys(f"sprint in ({sprint_ids}) AND assignee in ({assignees}) "
                                 "AND issuetype = Story AND statusCategory != Done ORDER BY key")
    groom_stories = []
    if groom_sprint:
        pm_clause = f"assignee in ({assignees}) OR " if pm_emails else ""
        groom_stories = search_keys(f"sprint = {groom_sprint['id']} AND ({pm_clause}assignee = currentUser()) "
                                    "AND issuetype = Story AND statusCategory != Done ORDER BY key")

    with ThreadPoolExecutor(WORKERS) as pool:
        issues = dict(zip(mine, pool.map(view, mine)))
        owner_id = next((issues[k]["fields"]["assignee"]["accountId"] for k in mine
                         if issues[k]["fields"].get("assignee")), None)
        if owner_id is None:
            probe = acli_json("workitem", "search", "--jql", "assignee = currentUser()",
                              "--fields", "key,assignee", "--limit", "1")
            owner_id = probe[0]["fields"]["assignee"]["accountId"] if probe else None

        rows, by_story = [], {}

        def story_row(story_key, source):
            row = by_story.get(story_key)
            if row is None:
                row = {"story": story_key, "source": source, "tasks": set(), "other_stories": []}
                by_story[story_key] = row
                rows.append(row)
            return row

        for key in mine:
            issue = issues[key]
            if (issue["fields"].get("issuetype") or {}).get("name") == "Story":
                story_row(key, "my_task")
                continue
            story_keys = story_keys_for(issue)
            if not story_keys:
                rows.append({"story": None, "source": "my_task", "tasks": {key}, "other_stories": []})
                continue
            row = story_row(story_keys[0], "my_task")
            row["tasks"].add(key)
            row["other_stories"] = story_keys[1:]

        candidates = [k for k in pm_stories if k not in by_story]
        groom_candidates = [k for k in groom_stories if k not in by_story and k not in candidates]
        missing = [k for k in candidates + groom_candidates if k not in issues]
        issues.update(zip(missing, pool.map(view, missing)))

        story_keys = [r["story"] for r in rows if r["story"]] + candidates + groom_candidates
        missing = [k for k in story_keys if k not in issues]
        issues.update(zip(missing, pool.map(view, missing)))
        linked = dict(zip(story_keys, pool.map(linked_task_keys, story_keys)))

        task_keys = {k for keys in linked.values() for k in keys} - issues.keys()
        issues.update(zip(task_keys, pool.map(view, task_keys)))

        def owns(key):
            assignee = issues[key]["fields"].get("assignee") or {}
            return owner_id is not None and assignee.get("accountId") == owner_id

        def involves_owner(key):
            return any(owns(k) for k in linked[key]) or (owner_id and mentions_owner(issues[key], owner_id))

        for key in candidates:
            if involves_owner(key):
                story_row(key, "pm_story")
        for key in groom_candidates:
            if owns(key) or involves_owner(key):
                story_row(key, "groom_story")
        for row in rows:
            if row["story"]:
                row["tasks"] |= set(linked[row["story"]])

        pr_keys = [k for k in issues if k in by_story or owns(k)]
        prs = dict(zip(pr_keys, pool.map(lambda k: search_prs(k, github_user), pr_keys)))

    def detail(key):
        f = issues[key]["fields"]
        status = f.get("status") or {}
        assignee = f.get("assignee") or {}
        item = {
            "key": key,
            "url": f"https://{site}/browse/{key}",
            "type": (f.get("issuetype") or {}).get("name"),
            "summary": f.get("summary"),
            "status": status.get("name"),
            "closed": (status.get("statusCategory") or {}).get("key") == "done",
            "assignee": assignee.get("displayName"),
            "assignee_role": roles.of(assignee) if assignee else None,
            "mine": owns(key),
        }
        # Someone else's finished Task only matters as a status; skip its history.
        if item["closed"] and not item["mine"] and item["type"] != "Story":
            return item
        item["updated"] = f.get("updated")
        tier = ("story" if item["type"] == "Story" else
                "mine_closed" if item["mine"] and item["closed"] else
                "mine" if item["mine"] else "other")
        item["comments"] = summarize_comments(f, roles, *COMMENT_BUDGET[tier])
        item["prs"] = prs.get(key, [])
        if item["type"] == "Story" and owner_id:
            asks = [c for c in (f.get("comment") or {}).get("comments", []) if mentions(c.get("body"), owner_id)]
            item["owner_mentions"] = {
                "in_description": mentions(f.get("description"), owner_id),
                "comments": [
                    {"author": (c.get("author") or {}).get("displayName"), "role": roles.of(c.get("author")),
                     "created": c.get("created"),
                     "text": " ".join(adf_text(c.get("body")).split())[:800]}
                    for c in asks[-2:]
                ],
            }
        return item

    output = {"board": args.board, "sprints": [s["name"] for s in sprints],
              "groom_sprint": groom_sprint["name"] if groom_sprint else None, "jira_user": jira_user,
              "active": [], "closed": []}
    for row in rows:
        entry = {
            "source": row["source"],
            "story": detail(row["story"]) if row["story"] else None,
            "tasks": [detail(k) for k in sorted(row["tasks"])],
            "other_stories": row["other_stories"],
        }
        own = [t for t in entry["tasks"] if t["mine"]] + ([entry["story"]] if entry["story"] else [])
        if all(i["closed"] for i in own):
            output["closed"].append((entry["story"] or entry["tasks"][0])["key"])
        else:
            output["active"].append(entry)

    json.dump(output, sys.stdout, ensure_ascii=False, separators=(",", ":"))
    print()


if __name__ == "__main__":
    main()
