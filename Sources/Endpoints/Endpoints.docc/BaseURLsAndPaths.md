# Base URLs and paths

Know how a relative path resolves against the base URL of a client.

## Overview

A ``Client`` resolves the relative URL of every ``Request`` against its base URL with the standard URL rules. Absolute URLs are left as they are.

Two rules cause most surprises:

- A base URL without a trailing slash loses its last path component.
- A path with a leading slash replaces the whole path of the base URL.

### Without a trailing slash

`https://base.test/api/v1` and the path `users` resolve to `https://base.test/api/users`. The component `v1` is dropped.

@Snippet(path: "Endpoints/Snippets/BaseURLs", slice: "droppedComponent")

### With a trailing slash

End the base URL with a slash. The same path now resolves to `https://base.test/api/v1/users`.

@Snippet(path: "Endpoints/Snippets/BaseURLs", slice: "trailingSlash")

### With a leading slash

The path `/users` resolves to `https://base.test/users`, whatever the base path is.

@Snippet(path: "Endpoints/Snippets/BaseURLs", slice: "leadingSlash")
