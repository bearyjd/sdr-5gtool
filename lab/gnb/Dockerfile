FROM ubuntu:26.04

ARG BUILD_JOBS=8
RUN apt-get update && apt-get install -y --no-install-recommends \
    build-essential ca-certificates cmake git ninja-build pkg-config \
    libfftw3-dev libmbedtls-dev libsctp-dev libyaml-cpp-dev libzmq3-dev \
    && rm -rf /var/lib/apt/lists/*
RUN git init -q /src \
    && git -C /src fetch -q --depth 1 https://github.com/ocudu/ocudu.git \
       76a15775c97010b58276f3cd8aed433620cdcce9 \
    && git -C /src checkout -q --detach FETCH_HEAD \
    && cmake -S /src -B /build -G Ninja -DCMAKE_BUILD_TYPE=Release \
       -DBUILD_TESTING=OFF -DENABLE_UHD=OFF -DENABLE_DPDK=OFF \
       -DENABLE_SIDEKIQ=OFF -DENABLE_ZEROMQ=ON -DENABLE_WERROR=OFF \
    && cmake --build /build --target gnb --parallel "${BUILD_JOBS}" \
    && install /build/apps/gnb/gnb /usr/local/bin/gnb \
    && rm -rf /src /build
