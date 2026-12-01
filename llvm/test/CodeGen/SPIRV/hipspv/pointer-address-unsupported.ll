; RUN: not opt -mtriple=spirv64-unknown-chipstar-shadervulkan -passes=hipspv-lower-to-hlsl-shape -S %s 2>&1 | FileCheck %s

; A pointer that is not rooted in a buffer argument is not stored as an
; address, and a pointer loaded from memory is not dereferenced.
; CHECK-DAG: error: {{.*}} in function store_loaded {{.*}}: unsupported use of pointer argument 0 by load
; CHECK-DAG: error: {{.*}} in function store_private {{.*}}: unsupported

define spir_kernel void @store_loaded(ptr addrspace(1) %pp, ptr addrspace(1) %out) {
  %v = load ptr addrspace(1), ptr addrspace(1) %pp, align 8
  store ptr addrspace(1) %v, ptr addrspace(1) %out, align 8
  ret void
}

define spir_kernel void @store_private(ptr addrspace(1) %out) {
  %a = alloca i32
  %g = addrspacecast ptr %a to ptr addrspace(1)
  store ptr addrspace(1) %g, ptr addrspace(1) %out, align 8
  ret void
}
