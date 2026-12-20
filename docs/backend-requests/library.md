# Backend requests: Digital Library (information only)

**Nothing here asks for a portal change.** The Digital Library's requests (one document by id, saving a document, the
content-level lock) are in [`community.md`](community.md). This note records one thing the app works out for itself, so
nobody goes looking for it on the server.

## My Contributions' chips are counted on the phone (15 Dec 2026)

**Today.** `GET /documents/categories` and `GET /documents/file-types` describe the whole library: the published
documents of every member (`DocumentsService.categories` and `fileTypes`, over `VISIBLE`). Neither route takes `mine`.
The website's Document Hub keeps those counts when its own My Contributions is on.

**What the app does.** The owner asked for My Contributions' chips to show the member's own documents ("I don't have the
Uploads but the numbers are showing", 15 Dec 2026). `ApiLibraryRepository.myFacets` reads
`GET /documents?mine=true&limit=100&page=N&sortBy=createdAt&sortDir=desc` until `meta.hasNext` is false, at most 10 pages,
and counts the way the two facet routes do: a category once per document, most used first; a format once per document
that holds it, in `DOCUMENT_FILE_TYPE_ORDER`; `meta.total` is the member's count. "Mine" covers every status (published,
in review, not published), as the list does. Signed out the API answers an empty page (and a 401 is read the same way),
so there are no chips. Details: [`docs/screens/library.md`](../screens/library.md), "My Contributions' chips".
