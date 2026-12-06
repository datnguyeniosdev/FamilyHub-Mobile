# Dart workspace monorepo

Status: accepted

## Decision
Use a Dart pub workspace with one app and three packages (core, design_system, native_services).

## Why
Packages enforce the dependency rule at compile time: design_system cannot import features, core cannot import Flutter. One lockfile, one analyze, shared lints. Cost: slightly longer setup than a single package.
