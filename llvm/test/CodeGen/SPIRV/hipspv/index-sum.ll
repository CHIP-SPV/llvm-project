; The element index of a sum of scaled indices is the sum of the indices, not
; the byte offset shifted back.
; RUN: opt -mtriple=spirv64-unknown-chipstar-shadervulkan -passes=hipspv-lower-to-hlsl-shape -S %s | FileCheck %s

; CHECK-LABEL: @k(
; CHECK-NOT: ashr
; CHECK: %[[#A:]] = mul i64 %[[#OFF:]], 4
; CHECK: %[[#B:]] = mul i64 %[[#I:]], 4
; CHECK: %[[#S:]] = add i64 %[[#OFF]], %[[#I]]
; CHECK: %[[#X:]] = add i64 %{{.*}}, %[[#S]]
; CHECK: call ptr addrspace(11) @llvm.spv.resource.getpointer{{.*}}, i64 %[[#X]])

define spir_kernel void @k(ptr addrspace(1) %p, i64 %off, i64 %i) {
  %q = getelementptr inbounds float, ptr addrspace(1) %p, i64 %off
  %g = getelementptr inbounds float, ptr addrspace(1) %q, i64 %i
  store float 0.0, ptr addrspace(1) %g, align 4
  ret void
}

; A negative constant offset divides to a negative index.
; CHECK-LABEL: @neg(
; CHECK-NOT: ashr
; CHECK: %[[#S:]] = add i64 -1, %[[#]]
; CHECK: %[[#X:]] = add i64 %{{.*}}, %[[#S]]
; CHECK: call ptr addrspace(11) @llvm.spv.resource.getpointer{{.*}}, i64 %[[#X]])

define spir_kernel void @neg(ptr addrspace(1) %p, i64 %i) {
  %q = getelementptr inbounds float, ptr addrspace(1) %p, i64 -1
  %g = getelementptr inbounds float, ptr addrspace(1) %q, i64 %i
  store float 0.0, ptr addrspace(1) %g, align 4
  ret void
}
