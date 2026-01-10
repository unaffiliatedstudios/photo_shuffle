# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.0.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

### Added
- EXIF metadata extraction for automatic location detection from GPS data
- `PhotoShuffle.Metadata` module for reading image EXIF data
- Two-tier location detection: EXIF metadata (primary) with hash-based fallback (secondary)
- Comprehensive test suite with unit tests for all public functions
- API design philosophy documentation explaining return value patterns

### Changed
- `smart_location/2` now attempts to extract location from EXIF metadata before falling back to hash-based assignment
- Added `exexif` as a runtime dependency for EXIF parsing
- Updated README with Smart Location Detection section
- Enhanced module documentation with EXIF feature details

### Fixed
- Empty locations list now raises descriptive `ArgumentError` instead of crashing with `ArithmeticError`
- Replaced placeholder test with comprehensive test suite
- Added validation to prevent division by zero in `smart_location/2`

## [0.1.0] - 2026-01-09

### Added
- Initial release of PhotoShuffle
- Core functionality for processing and shuffling images
- Smart title generation from filenames
- Deterministic location mapping via path hashing
- Pluggable file system behaviour for testing
- Local filesystem implementation
- Comprehensive documentation and examples
- Support for custom URL builders

[0.1.0]: https://github.com/unaffiliatedstudios/photo_shuffle/releases/tag/v0.1.0
