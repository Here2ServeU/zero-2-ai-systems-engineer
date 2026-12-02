# ADR 0001: Build the search index into the image

**Status:** Accepted · **Chapter:** 17

## Decision
`docker build` cuts the books into passages and builds the index (`python -m rag.index build`).
The index ships inside the image, next to the code that reads it. Changing a policy = a new image,
released like any other change (Chapter 14), after the library exam passes (Chapter 09's CI).

## Why
- **Every copy answers the same.** No copy can have a half-updated index.
- **Fast, simple start.** No init container, no shared disk, no database to reach before `/ready`.
- **Versioned and signed** with the image: you can say exactly which books answered a question on
  any day (the `fingerprint` in `/ready`), and roll back books like code.

## Consequences
- Fine for thousands of passages. For millions, or books that change every minute, move to a
  vector database (pgvector on RDS, Amazon OpenSearch, Azure AI Search, Vertex AI Vector Search)
  and update it with a pipeline; the `Index.search` interface stays the same.
