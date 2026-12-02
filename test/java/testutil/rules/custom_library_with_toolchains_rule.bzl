"""Custom rule for testing switching toolchain types from @bazel_tools to @rules_java"""

load("//java/common:java_common.bzl", "java_common")
load("//java/common:java_semantics.bzl", "semantics")

def _custom_library_impl(ctx):
    java_toolchain = semantics.find_java_toolchain(ctx)
    output_jar = ctx.actions.declare_file("lib" + ctx.label.name + ".jar")
    compilation_provider = java_common.compile(
        ctx,
        source_files = ctx.files.srcs,
        output = output_jar,
        java_toolchain = java_toolchain,
    )
    interface_jar = java_common.run_ijar(
        ctx.actions,
        jar = output_jar,
        java_toolchain = java_toolchain,
    )
    return [DefaultInfo(files = depset([output_jar, interface_jar])), compilation_provider]

custom_library_with_bazel_tools_toolchain_type = rule(
    _custom_library_impl,
    attrs = {"srcs": attr.label_list(allow_files = [".java"])},
    toolchains = [Label("@bazel_tools//tools/jdk:toolchain_type")],
    fragments = ["java"],
)

custom_library_with_rules_java_toolchain_type = rule(
    _custom_library_impl,
    attrs = {"srcs": attr.label_list(allow_files = [".java"])},
    toolchains = [Label("//toolchains:toolchain_type")],
    fragments = ["java"],
)
