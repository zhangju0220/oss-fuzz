FROM zhangzhang1/oss-fuzz-base-clang-full:riscv64

RUN mkdir /indexer
WORKDIR /indexer
COPY . /indexer

# 1. 让链接器全局感知 libc++ 库路径
RUN echo "/usr/local/lib/riscv64-unknown-linux-gnu" > /etc/ld.so.conf.d/libcxx-riscv64.conf \
    && ldconfig

RUN apt-get update && apt-get install -y libsqlite3-dev make zlib1g-dev 
RUN rm -rf build && mkdir build && cd build && \
    cmake .. \
      -DCMAKE_C_COMPILER=/usr/local/bin/clang \
      -DCMAKE_CXX_COMPILER=/usr/local/bin/clang++ \
      -DCMAKE_CXX_FLAGS="-stdlib=libc++ -I/usr/local/include/riscv64-unknown-linux-gnu/c++/v1 -fno-rtti" \
      -DCMAKE_EXE_LINKER_FLAGS="-stdlib=libc++ -L/usr/local/lib/riscv64-unknown-linux-gnu" \
      -DLLVM_LINK_LLVM_DYLIB=OFF \
    && cmake --build . -j -v
