# Oriane K8s CLI Tests

Tests are organized by execution time and scope:

## Test Categories

### Unit Tests (`tests/unit/`)
- **Execution time**: < 1 second
- **Scope**: Individual functions and modules
- **Dependencies**: None (uses stubs/mocks)
- **Examples**:
  - `create_cluster.test.sh` - Tests cluster creation with kubectl stub
  - `styles.test.sh` - Tests color and print functions
  - `navigation.test.sh` - Tests navigation functions

### Integration Tests (`tests/integration/`)
- **Execution time**: 1-10 seconds
- **Scope**: Multiple modules working together
- **Dependencies**: May require local resources
- **Examples**:
  - `menu.test.sh` - Tests menu system integration

### E2E Tests (`tests/e2e/`)
- **Execution time**: > 10 seconds
- **Scope**: Full application workflows
- **Dependencies**: May require external services
- **Note**: Currently empty, will contain end-to-end tests in the future

## Running Tests

- Run all tests: `./test.sh`
- Run specific category: `./test.sh unit` or `./test.sh integration`
- Run individual test: `bash tests/unit/styles.test.sh`
