"""Allow running the package as a module: python -m video_to_audio"""

from .wizard import main

if __name__ == "__main__":
    raise SystemExit(main())
