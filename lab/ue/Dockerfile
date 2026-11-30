FROM ubuntu:22.04 AS build

ARG BUILD_JOBS=2
RUN apt-get update && apt-get install -y --no-install-recommends \
    build-essential ca-certificates cmake git libboost-program-options-dev \
    libconfig++-dev libfftw3-dev libmbedtls-dev libsctp-dev libzmq3-dev \
    && rm -rf /var/lib/apt/lists/*
RUN git clone --depth 1 --branch release_23_11 https://github.com/srsran/srsRAN_4G.git /src
RUN cmake -S /src -B /build -DCMAKE_BUILD_TYPE=Release -DENABLE_UHD=OFF \
    -DENABLE_BLADERF=OFF -DENABLE_SOAPYSDR=OFF -DENABLE_RF_PLUGINS=OFF \
    && cmake --build /build --target srsue --parallel "${BUILD_JOBS}"

FROM ubuntu:22.04
RUN apt-get update && apt-get install -y --no-install-recommends \
    iproute2 iputils-ping libboost-program-options1.74.0 libconfig++9v5 \
    libfftw3-single3 libmbedcrypto7 libmbedtls14 libmbedx509-1 libsctp1 libzmq5 \
    && rm -rf /var/lib/apt/lists/*
COPY --from=build /build/srsue/src/srsue /usr/local/bin/srsue
