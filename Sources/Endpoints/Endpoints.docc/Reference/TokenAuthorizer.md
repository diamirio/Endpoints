# ``TokenAuthorizer``

## Overview

Learn: <doc:TokenRefresh>.

`refresh(after:)` returns `nil` when the user is signed out. Share one instance with ``AuthMiddleware`` so both use the same refresh.

@Snippet(path: "Endpoints/Snippets/Authentication", slice: "authorizer")
