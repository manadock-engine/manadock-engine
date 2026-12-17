# Security

## Reporting a problem

If you find a security problem in this engine or in a patch here, please write to the support address
on https://manadock.app instead of opening a public issue. We answer within a few days and will credit
you if you want.

## What this repository contains

- Build instructions and patches only. No keys, signing certificates, passwords, tokens, server
  addresses or user data are stored here, and the build needs none of them.
- Upstream sources are pinned by SHA-256 in `third_party/sources.lock.json`; Bazel refuses a download
  that does not match.
- No CI runs on this repository, so pull requests cannot run code with any secrets.

## What it does not contain

The ManaDock app, its update channel and its servers are not part of this repository. Builds of the
engine made from here are not signed by us; the engine inside ManaDock is signed and notarized by Apple
as part of the app.
