FROM zhangzhang1/oss-fuzz-base-clang-full

RUN mkdir /indexer
WORKDIR /indexer
COPY . /indexer

# 1. 让链接器全局感知 libc++ 库路径
RUN echo "/usr/local/lib/riscv64-unknown-linux-gnu" > /etc/ld.so.conf.d/libcxx-riscv64.conf \
    && ldconfig

RUN apt-get update && apt-get install -y libsqlite3-dev make zlib1g-dev 
RUN rm -rf build && mkdir build && cd build && cmake .. && cmake --build . -j -v
