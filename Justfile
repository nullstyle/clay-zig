# clay-zig — Justfile for common development tasks

# Default recipe: build the library
default: build

# Build the static library
build:
    zig build

# Run all tests
test:
    zig build test

# Build in release mode
release:
    zig build -Doptimize=ReleaseFast

# Clean build artifacts
clean:
    rm -rf .zig-cache zig-out
