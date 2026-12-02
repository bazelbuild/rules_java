"""Bazel tests for java_common APIs"""

load("@rules_testing//lib:analysis_test.bzl", "analysis_test", "test_suite")
load("@rules_testing//lib:util.bzl", "util")
load("//java/common:java_common.bzl", "java_common")
load("//java/common:java_semantics.bzl", "semantics")
load("//test/java/testutil:rules/custom_java_info_rule.bzl", "custom_java_info_rule")

def _test_java_common_pack_sources_with_external_resource(name):
    util.helper_target(
        custom_java_info_rule,
        name = name + "/custom",
        output_jar = name + "/custom.jar",
        sources = [
            ":InternalLib.java",
            "@other_repo//:ExternalLib.java",
        ],
        pack_sources = True,
    )

    analysis_test(
        name = name,
        impl = _test_java_common_pack_sources_with_external_resource_impl,
        target = name + "/custom",
    )

def _test_java_common_pack_sources_with_external_resource_impl(env, target):
    assert_that_action = env.expect.that_target(target).action_generating("{package}/{name}-src.jar")
    assert_that_action.argv().contains_at_least([
        "--resources",
        "{package}/InternalLib.java:bazel/common/InternalLib.java",
        "external/+test_repositories_ext+other_repo/ExternalLib.java:ExternalLib.java",
    ]).in_order()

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

_custom_library_with_bazel_tools_toolchain_type = rule(
    _custom_library_impl,
    attrs = {"srcs": attr.label_list(allow_files = [".java"])},
    toolchains = [Label("@bazel_tools//tools/jdk:toolchain_type")],
    fragments = ["java"],
)

_custom_library_with_rules_java_toolchain_type = rule(
    _custom_library_impl,
    attrs = {"srcs": attr.label_list(allow_files = [".java"])},
    toolchains = [Label("//toolchains:toolchain_type")],
    fragments = ["java"],
)

def _test_compile_with_either_toolchain_type(name):
    util.helper_target(
        _custom_library_with_bazel_tools_toolchain_type,
        name = name + "/bazel_tools",
        srcs = ["Main.java"],
    )
    util.helper_target(
        _custom_library_with_rules_java_toolchain_type,
        name = name + "/rules_java",
        srcs = ["Main.java"],
    )

    analysis_test(
        name = name,
        impl = _test_compile_with_either_toolchain_type_impl,
        targets = {
            "bazel_tools": name + "/bazel_tools",
            "rules_java": name + "/rules_java",
        },
    )

def _test_compile_with_either_toolchain_type_impl(env, targets):
    for target in [targets.bazel_tools, targets.rules_java]:
        env.expect.that_target(target).action_named("Javac")
        env.expect.that_target(target).action_named("JavaIjar")

def java_common_tests(name):
    test_suite(
        name = name,
        tests = [
            _test_java_common_pack_sources_with_external_resource,
            _test_compile_with_either_toolchain_type,
        ],
    )
