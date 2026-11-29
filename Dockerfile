FROM ubuntu:20.04@sha256:8feb4d8ca5354def3d8fce243717141ce31e2c428701f6682bd2fafe15388214
RUN apt-get update && DEBIAN_FRONTEND=noninteractive apt-get -o Acquire::Retries=3 install -y --no-install-recommends \
    autoconf automake build-essential ca-certificates cmake gcc-10 g++-10 git jq libtool perl wget \
    && rm -rf /var/lib/apt/lists/*
ENV CC=gcc-10 CXX=g++-10
