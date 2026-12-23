# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.0.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [0.2.0] - 2026-12-23

PhotoShuffle is now domain-neutral: it no longer assumes that images show construction projects.

### Added
- `:metadata` option for `process_images/3`, and a `:metadata` field on `PhotoShuffle.Image`, for
  data defined by your application. `Image.to_map/1` includes it
- `:recursive` option for `process_images/3`, off by default. Custom file systems can support
  it by implementing the new optional `list_images/2` callback
- `:default_title` option for `process_images/3` and `generate_title/2`
- `:file_system` option for `process_images/3`, to choose a file system at runtime

### Changed
- **Titles:** camera filenames and filenames without letters now give "Untitled" instead of an
  invented project description
- **Titles:** acronyms and interior capitals are kept ("HVAC" is no longer "Hvac"), and
  directories in the given path are ignored
- **Locations:** there is no default list any more. Unless you configure `:locations`,
  `locations/0` returns `[]` and every image's location is `nil`
- **Locations:** `hash_path/1` uses a well-distributed hash, and `process_images/3` hashes the
  path relative to the scanned directory. Existing images will change location once; after
  that, locations no longer depend on where the application is deployed
- **URLs:** default image URLs are percent-encoded. If you encode `src` yourself, stop doing so

### Fixed
- `smart_location/2` returns `nil` instead of raising when no locations are configured
- Image extensions are matched in any case, such as `.Jpg`
- Directories named like images, such as `album.jpg`, are no longer listed as images
- Documentation examples that did not match the actual results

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

[0.2.0]: https://github.com/unaffiliatedstudios/photo_shuffle/compare/v0.1.0...v0.2.0
[0.1.0]: https://github.com/unaffiliatedstudios/photo_shuffle/releases/tag/v0.1.0
