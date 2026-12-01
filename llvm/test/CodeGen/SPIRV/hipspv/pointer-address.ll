; RUN: opt -mtriple=spirv64-unknown-chipstar-shadervulkan -passes=hipspv-lower-to-hlsl-shape -S %s | FileCheck %s
; RUN: opt -mtriple=spirv64-unknown-chipstar-shadervulkan -passes=hipspv-lower-to-hlsl-shape %s -o %t.bc
; RUN: %if spirv-tools %{ llc -O0 -mtriple=spirv64-unknown-chipstar-shadervulkan %t.bc -o - -filetype=obj | spirv-val --target-env vulkan1.3 %}

; A pointer argument whose address is used passes it after its offset, as a
; second i64 of the push constant field; its address is that plus the byte
; offset of the pointer, and 0 for null.

; CHECK: %int_math.pc = type { { i64, i64 }, i64 }
; CHECK: %cross_icmp.pc = type { { i64, i64 }, { i64, i64 }, i64 }
; CHECK: %store_ptr.pc = type { { i64, i64 }, i64, i32 }
; CHECK: %plain.pc = type { i64, i32 }

; ptrtoint and ptrtoaddr used as integers, as in crc64's `(size_t)p & 3`.
; CHECK-LABEL: define spir_func void @int_math()
; CHECK: %[[#A:]] = load i64, ptr addrspace(13) getelementptr inbounds nuw (i8, ptr addrspace(13) @int_math.pc, i64 8)
; CHECK: %[[#I:]] = add i64 %[[#A]], 12
; CHECK: and i64 %[[#I]], 3
; CHECK: add i64 %[[#A]], 100
; CHECK: sub i64
; CHECK-NOT: unsupported
; CHECK-NOT: ptrtoint
; CHECK-NOT: ptrtoaddr
define spir_kernel void @int_math(ptr addrspace(1) %p, ptr addrspace(1) %out) {
  %g = getelementptr inbounds i8, ptr addrspace(1) %p, i64 12
  %i = ptrtoint ptr addrspace(1) %g to i64
  %m = and i64 %i, 3
  %e = getelementptr inbounds i8, ptr addrspace(1) %p, i64 100
  %a = ptrtoaddr ptr addrspace(1) %e to i64
  %d = sub i64 %a, %i
  %s = add i64 %d, %m
  store i64 %s, ptr addrspace(1) %out, align 8
  ret void
}

; icmp between pointers of two different arguments compares their addresses.
; The bindings of arguments only compared stay alive through a volatile load.
; CHECK-LABEL: define spir_func void @cross_icmp()
; CHECK: load volatile i32
; CHECK: load volatile i32
; CHECK: %[[#B:]] = load i64, ptr addrspace(13) getelementptr inbounds nuw (i8, ptr addrspace(13) @cross_icmp.pc, i64 8)
; CHECK: %[[#E:]] = load i64, ptr addrspace(13) getelementptr inbounds nuw (i8, ptr addrspace(13) getelementptr inbounds nuw (i8, ptr addrspace(13) @cross_icmp.pc, i64 16), i64 8)
; CHECK: icmp ult i64 %[[#B]], %[[#E]]
; CHECK-NOT: unsupported
define spir_kernel void @cross_icmp(ptr addrspace(1) %b, ptr addrspace(1) %e, ptr addrspace(1) %out) {
  %c = icmp ult ptr addrspace(1) %b, %e
  %z = zext i1 %c to i32
  store i32 %z, ptr addrspace(1) %out, align 4
  ret void
}

; A pointer stored to global memory is stored as its address; null is 0.
; CHECK-LABEL: define spir_func void @store_ptr()
; CHECK: %[[#A:]] = load i64, ptr addrspace(13) getelementptr inbounds nuw (i8, ptr addrspace(13) @store_ptr.pc, i64 8)
; CHECK: %[[#P:]] = add i64 %[[#A]], 32
; CHECK: %[[#S:]] = select i1 %{{.*}}, i64 0, i64 %[[#P]]
; CHECK: store i64 %[[#S]]
; CHECK-NOT: unsupported
define spir_kernel void @store_ptr(ptr addrspace(1) %data, ptr addrspace(1) %table, i32 %z) {
  %p = getelementptr inbounds i32, ptr addrspace(1) %data, i64 8
  %c = icmp eq i32 %z, 0
  %v = select i1 %c, ptr addrspace(1) null, ptr addrspace(1) %p
  store ptr addrspace(1) %v, ptr addrspace(1) %table, align 8
  ret void
}

; An argument whose address is not used keeps its 8 byte field.
; CHECK-LABEL: define spir_func void @plain()
define spir_kernel void @plain(ptr addrspace(1) %p, i32 %x) {
  store i32 %x, ptr addrspace(1) %p, align 4
  ret void
}

; An address through phi, addrspacecast, the inttoptr(ptrtoint) coercion, and
; an ordered comparison with null (null's address is 0).
define spir_kernel void @paths(ptr addrspace(1) %p, ptr addrspace(1) %out, i32 %c) {
entry:
  %cc = icmp ne i32 %c, 0
  br i1 %cc, label %a, label %b
a:
  %g = getelementptr inbounds i32, ptr addrspace(1) %p, i64 4
  br label %j
b:
  %h = getelementptr inbounds i32, ptr addrspace(1) %p, i64 2
  br label %j
j:
  %q = phi ptr addrspace(1) [ %g, %a ], [ %h, %b ]
  %gen = addrspacecast ptr addrspace(1) %q to ptr addrspace(4)
  %i = ptrtoint ptr addrspace(4) %gen to i64
  %pi = ptrtoint ptr addrspace(1) %p to i64
  %p2 = inttoptr i64 %pi to ptr addrspace(1)
  %i2 = ptrtoint ptr addrspace(1) %p2 to i64
  %gt = icmp ugt ptr addrspace(1) %q, null
  %z = zext i1 %gt to i64
  %s = add i64 %i, %i2
  %t = add i64 %s, %z
  store i64 %t, ptr addrspace(1) %out, align 8
  ret void
}

; A pointer stored to the buffer it points into stores the argument's address.
define spir_kernel void @self_store(ptr addrspace(1) %p) {
  store ptr addrspace(1) %p, ptr addrspace(1) %p, align 8
  ret void
}

; An unused instruction derived from two arguments is erased once.
define spir_kernel void @dead_mixed(ptr addrspace(1) %p, ptr addrspace(1) %q, i32 %c) {
entry:
  %cc = icmp ne i32 %c, 0
  %s = select i1 %cc, ptr addrspace(1) %p, ptr addrspace(1) %q
  br i1 %cc, label %a, label %j
a:
  br label %j
j:
  %ph = phi ptr addrspace(1) [ %p, %a ], [ %q, %entry ]
  store i32 1, ptr addrspace(1) %p, align 4
  ret void
}

; CHECK-LABEL: define spir_func void @paths()
; CHECK: %[[#PA:]] = load i64, ptr addrspace(13) getelementptr inbounds nuw (i8, ptr addrspace(13) @paths.pc, i64 8)
; CHECK: %[[#G:]] = add i64 %[[#PA]], 16
; CHECK: %[[#H:]] = add i64 %[[#PA]], 8
; CHECK: %[[#Q:]] = phi i64 [ %[[#G]], %a ], [ %[[#H]], %b ]
; CHECK: icmp ugt i64 %[[#Q]], 0
; CHECK: add i64 %[[#Q]], %[[#PA]]

; CHECK-LABEL: define spir_func void @self_store()
; CHECK: %[[#SA:]] = load i64, ptr addrspace(13) getelementptr inbounds nuw (i8, ptr addrspace(13) @self_store.pc, i64 8)
; CHECK: store i64 %[[#SA]]

; CHECK-LABEL: define spir_func void @dead_mixed()
; CHECK-NOT: select
; CHECK-NOT: phi
