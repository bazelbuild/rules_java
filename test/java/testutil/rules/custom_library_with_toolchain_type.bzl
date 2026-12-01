"""Helper rules for testing compilation from rules that request either Java toolchain type label"""

load("//java/common:java_common.bzl", "java_common")
load("//java/common:java_semantics.bzl", "semantics")

_BAZEL_TOOLS_TOOLCHAIN_TYPE = Label("@bazel_tools//tools/jdk:toolchain_type")
_RULES_JAVA_TOOLCHAIN_TYPE = Label("//toolchains:toolchain_type")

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
    toolchains = [_BAZEL_TOOLS_TOOLCHAIN_TYPE],
    fragments = ["java"],
)

custom_library_with_rules_java_toolchain_type = rule(
    _custom_library_impl,
    attrs = {"srcs": attr.label_list(allow_files = [".java"])},
    toolchains = [_RULES_JAVA_TOOLCHAIN_TYPE],
    fragments = ["java"],
)
