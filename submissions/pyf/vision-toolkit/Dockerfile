FROM ubuntu:20.04 AS builder

ENV DEBIAN_FRONTEND=noninteractive

RUN apt-get update && apt-get install -y \
    build-essential \
    cmake \
    libopencv-dev \
    libgtest-dev \
    && rm -rf /var/lib/apt/lists/*

WORKDIR /build

COPY . .

# 全新的构建，没有缓存冲突
RUN rm -rf build && \
    mkdir build && \
    cd build && \
    cmake .. && \
    make -j$(nproc)

FROM ubuntu:20.04

RUN apt-get update && apt-get install -y \
    libopencv-core-dev \
    libopencv-imgproc-dev \
    && rm -rf /var/lib/apt/lists/*

WORKDIR /app

COPY --from=builder /build/build/app /app/
COPY --from=builder /build/build/demo /app/
COPY --from=builder /build/build/libvision_toolkit.a /app/lib/

CMD ["./demo"]
