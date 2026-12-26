"""Maintenance jobs. Run: python -m app.jobs purge"""

import logging
import sys

from app.config import get_settings
from app.logging import configure_logging
from app.services import account

log = logging.getLogger("focusflow.jobs")


def main(argv: list[str]) -> int:
    """Entry point."""
    configure_logging(get_settings().log_level)
    if argv[1:] != ["purge"]:
        print("usage: python -m app.jobs purge", file=sys.stderr)
        return 2
    removed = account.purge()
    log.info("purged deleted accounts", extra={"status": removed})
    return 0


if __name__ == "__main__":  # pragma: no cover
    raise SystemExit(main(sys.argv))
