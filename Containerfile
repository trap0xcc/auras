FROM docker.io/library/debian:bookworm-slim@sha256:e67eeead736ff7bbe258ef088bff683635c561b1fcfefad0806c1df4ab49ce0e
RUN apt-get update && apt-get install -y --no-install-recommends lua5.1=5.1.5-9 lua-filesystem=1.8.0-3 lua-check=1.1.0-1 && rm -rf /var/lib/apt/lists/*
WORKDIR /work
ENTRYPOINT ["lua5.1"]
