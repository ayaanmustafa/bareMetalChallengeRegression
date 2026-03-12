from wasmtime import Store, Module, Linker, WasiConfig

store = Store()

wasi_cfg = WasiConfig()
wasi_cfg.inherit_stdout()   
wasi_cfg.inherit_stderr()
store.set_wasi(wasi_cfg)


linker = Linker(store.engine)
linker.define_wasi()

module = Module.from_file(store.engine, "train.wasm")

instance = linker.instantiate(store, module)

memory = instance.exports(store)["memory"]

def load_bin(fname, offset):
    with open(fname, "rb") as f:
        data = f.read()
        mem_ptr = memory.data_ptr(store)   
        for i, b in enumerate(data):
            mem_ptr[offset + i] = b

load_bin("X_train.bin", 16384)
load_bin("y_train.bin", 30784)
load_bin("X_test.bin", 45184)
load_bin("y_test.bin", 48064)


import time
t1 = time.time()
instance.exports(store)["_start"](store)
t2 = time.time()
print(f"time taken: {t2-t1:.3f}s")