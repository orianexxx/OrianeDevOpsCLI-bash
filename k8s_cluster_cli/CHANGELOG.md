# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.0.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [0.1.3] - 2025-07-29

### Added

- Interactive menus with arrow-key navigation and visual selection
- Support for up/down arrows to move selection
- Support for Enter/right-arrow to confirm selection
- Support for q/Q to go back/exit
- Proper cursor hiding/showing during menu navigation

## [0.1.2] - 2025-07-29

### Added

- tests/create_cluster.test.sh unit test script
- test.sh test runner with logs
- oriane-k8s-cli interactive menu with ASCII art, emoji UI, and test integration

### Changed

- N/A

### Fixed

- N/A

---

## [0.1.1] - 2025-07-29

### Added

- install.sh script to automate kubectl installation
- functions/create_cluster.sh interactive helper to create or update kubeconfig cluster entries

### Changed

- N/A

### Deprecated

- N/A

### Removed

- N/A

### Fixed

- N/A

### Security

- N/A

## [0.1.0] - 2024-01-XX

### Added

- Initial release
- Basic CLI functionality
- Project documentation
- Development setup scripts

---

## Version History

- **0.1.2** - Added tests, test runner, and interactive CLI menu
- **0.1.1** - Added kubectl installer and cluster creation helper
- **0.1.0** - Initial release with basic CLI functionality

## Contributing

When contributing to this project, please update this changelog by adding a new entry under the [Unreleased] section. The entry should follow the format:

```
### Added
- New feature description

### Changed
- Changed feature description

### Deprecated
- Deprecated feature description

### Removed
- Removed feature description

### Fixed
- Bug fix description

### Security
- Security fix description
```

## Release Process

1. Update version number in relevant files
2. Update this changelog with release date
3. Create git tag for the release
4. Push changes and tags to repository
