# ``ResponseValidator``

## Overview

Learn: <doc:Validation>.

`validate(response:data:)` throws to reject a response. A ``StatusCodeError`` becomes the reason `status` of an ``EndpointsError``. Any other error becomes the reason `validation`.
