#!/usr/bin/env python3
"""Collect the staff-config Jira user's active-sprint work as JSON, grouped by Story.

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
VIEW_FIELDS = "summary,status,issuetype,assignee,parent,issuelinks,comment,updated"
COMMENT_LIMIT = 4
EXCERPT_CHARS = 1500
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


def summarize_comments(fields, roles):
    comments = (fields.get("comment") or {}).get("comments", [])
    return {
        "total": len(comments),
        "recent": [
            {
                "author": (c.get("author") or {}).get("displayName"),
                "role": roles.of(c.get("author")),
                "created": c.get("created"),
                "updated": c.get("updated"),
                "text": " ".join(adf_text(c.get("body")).split())[:EXCERPT_CHARS],
            }
            for c in comments[-COMMENT_LIMIT:]
        ],
    }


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
    jira_user = config.get("jira", {}).get("user", "")
    github_user = config.get("github", {}).get("user", "")
    if not jira_user:
        sys.exit("staff-config has no jira.user")
    roles = Roles(config)
    site = config.get("jira", {}).get("site") or "appier.atlassian.net"

    auth = run(["acli", "jira", "auth", "status"])
    auth_email = next((line.split(":", 1)[1].strip() for line in auth.splitlines()
                       if line.strip().startswith("Email:")), "")
    if local_name(auth_email) != local_name(jira_user):
        sys.exit(f"acli is signed in as {auth_email or 'unknown'}, not staff-config jira.user {jira_user}")

    sprints = acli_json("board", "list-sprints", "--id", str(args.board), "--state", "active").get("sprints", [])
    if not sprints:
        sys.exit(f"board {args.board} has no active sprint")
    sprint_ids = ",".join(str(s["id"]) for s in sprints)

    # acli returns null rows when --paginate is combined with a single field.
    jql = f"sprint in ({sprint_ids}) AND assignee = currentUser() ORDER BY key"
    mine = [i["key"] for i in acli_json("workitem", "search", "--jql", jql,
                                        "--fields", "key,summary", "--paginate") if i]

    with ThreadPoolExecutor(WORKERS) as pool:
        issues = dict(zip(mine, pool.map(view, mine)))

        rows, by_story = [], {}
        for key in mine:
            issue = issues[key]
            is_story = (issue["fields"].get("issuetype") or {}).get("name") == "Story"
            story_keys = [key] if is_story else story_keys_for(issue)
            if not story_keys:
                rows.append({"story": None, "tasks": [key], "other_stories": []})
                continue
            row = by_story.get(story_keys[0])
            if row is None:
                row = {"story": story_keys[0], "tasks": [], "other_stories": story_keys[1:]}
                by_story[story_keys[0]] = row
                rows.append(row)
            if not is_story:
                row["tasks"].append(key)

        missing = [r["story"] for r in rows if r["story"] and r["story"] not in issues]
        issues.update(zip(missing, pool.map(view, missing)))

        keys = list(issues)
        prs = dict(zip(keys, pool.map(lambda k: search_prs(k, github_user), keys)))

    def detail(key):
        f = issues[key]["fields"]
        status = f.get("status") or {}
        return {
            "key": key,
            "url": f"https://{site}/browse/{key}",
            "type": (f.get("issuetype") or {}).get("name"),
            "summary": f.get("summary"),
            "status": status.get("name"),
            "closed": (status.get("statusCategory") or {}).get("key") == "done",
            "assignee": (f.get("assignee") or {}).get("displayName"),
            "updated": f.get("updated"),
            "comments": summarize_comments(f, roles),
            "prs": prs[key],
        }

    output = {"board": args.board, "sprints": [s["name"] for s in sprints], "jira_user": jira_user,
              "active": [], "closed": []}
    for row in rows:
        entry = {
            "story": detail(row["story"]) if row["story"] else None,
            "tasks": [detail(k) for k in row["tasks"]],
            "other_stories": row["other_stories"],
        }
        own = entry["tasks"] or [entry["story"]]
        output["closed" if all(i["closed"] for i in own) else "active"].append(entry)

    json.dump(output, sys.stdout, ensure_ascii=False, indent=2)
    print()


if __name__ == "__main__":
    main()
