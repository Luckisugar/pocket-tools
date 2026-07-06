"""Video to Audio — modular interactive video-to-audio extractor.

Public entry points:
- video_to_audio.wizard:main / run_wizard
- python -m video_to_audio
- python video-to-audio.py (thin launcher)
"""

from .config import VERSION

__version__ = VERSION

__all__ = ["__version__"]
