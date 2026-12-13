"""Open a local T3 notification whose native click action is unavailable."""

import os
from pathlib import Path
import sqlite3
import sys
from uuid import UUID


def thread_url(data, title):
    with sqlite3.connect((data / "statev2.sqlite").as_uri() + "?mode=ro", uri=True) as db:
        rows = db.execute(
            """SELECT thread_id FROM orchestration_v2_projection_threads
               WHERE title = ? AND deleted_at IS NULL AND archived_at IS NULL
               LIMIT 2""",
            (title,),
        ).fetchall()
    if len(rows) != 1:
        return None
    environment = UUID((data / "environment-id").read_text().strip())
    return f"t3code://threads/{environment}/{UUID(rows[0][0])}"


if __name__ == "__main__":
    home = Path(os.environ.get("T3CODE_HOME", Path.home() / ".t3"))
    try:
        url = thread_url(home.resolve() / "userdata", sys.argv[1])
    except (OSError, sqlite3.Error, ValueError):
        sys.exit(1)
    if url:
        os.execlp("xdg-open", "xdg-open", url)
