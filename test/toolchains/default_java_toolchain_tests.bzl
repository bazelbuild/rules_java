"""Tests for the tools of the default Java toolchain."""

load("@rules_testing//lib:analysis_test.bzl", "analysis_test", "test_suite")
load("//java/common:java_common.bzl", "java_common")

def _test_proguard_allowlister_is_prebuilt(name):
    analysis_test(
        name = name,
        impl = _test_proguard_allowlister_is_prebuilt_impl,
        target = Label("//toolchains:current_java_toolchain"),
    )

def _test_proguard_allowlister_is_prebuilt_impl(env, target):
    # Building the allowlister from source would make every Java build need a
    # C++ toolchain for its execution platform. All platforms CI runs on have a
    # prebuilt binary in java_tools.
    executable = target[java_common.JavaToolchainInfo].proguard_allowlister.executable
    env.expect.where(path = executable.path).that_bool(executable.is_source).equals(True)
    env.expect.that_str(executable.short_path).contains("remote_java_tools_")

def default_java_toolchain_tests(name):
    test_suite(
        name = name,
        tests = [
            _test_proguard_allowlister_is_prebuilt,
        ],
    )
