; RUN: opt -mtriple=spirv64-unknown-chipstar-shadervulkan -passes=hipspv-lower-to-hlsl-shape -S %s | FileCheck %s
; RUN: opt -mtriple=spirv64-unknown-chipstar-shadervulkan -passes=hipspv-lower-to-hlsl-shape %s -o %t.bc
; RUN: %if spirv-tools %{ llc -O0 -mtriple=spirv64-unknown-chipstar-shadervulkan %t.bc -o - -filetype=obj | spirv-val --target-env vulkan1.3 %}

; A pointer that is an argument pointer or null: null is the null argument
; offset (1 << 63) minus the argument's own offset.

; CHECK-LABEL: define spir_func void @pick()
; CHECK: %[[#O:]] = load i64, ptr addrspace(13) @pick.pc
; CHECK: %[[#N:]] = sub i64 -9223372036854775808, %[[#O]]
; CHECK: phi i64 [ 16, %a ], [ %[[#N]], %b ]
; CHECK: icmp eq i64 %{{.*}}, -9223372036854775808
; CHECK-NOT: unsupported

define spir_kernel void @pick(ptr addrspace(1) %p, i32 %use) {
entry:
  %c = icmp ne i32 %use, 0
  br i1 %c, label %a, label %b
a:
  %g = getelementptr inbounds float, ptr addrspace(1) %p, i64 4
  br label %j
b:
  br label %j
j:
  %q = phi ptr addrspace(1) [ %g, %a ], [ null, %b ]
  %isnull = icmp eq ptr addrspace(1) %q, null
  br i1 %isnull, label %done, label %st
st:
  store float 1.0, ptr addrspace(1) %q, align 4
  br label %done
done:
  ret void
}
