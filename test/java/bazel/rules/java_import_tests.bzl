"""Tests for the Bazel java_import rule"""

load("@rules_testing//lib:analysis_test.bzl", "analysis_test", "test_suite")
load("@rules_testing//lib:util.bzl", "util")
load("//java:java_import.bzl", "java_import")
load("//test/java/testutil:java_info_subject.bzl", "java_info_subject")

def _test_import_deps_checker_checking_mode(name):
    util.helper_target(
        java_import,
        name = name + "/import-jar",
        jars = ["import.jar"],
        deps = [name + "/depjar"],
    )
    util.helper_target(
        java_import,
        name = name + "/depjar",
        jars = ["depjar.jar"],
    )

    analysis_test(
        name = name,
        impl = _test_import_deps_checker_checking_mode_impl,
        target = name + "/import-jar",
    )

def _test_import_deps_checker_checking_mode_impl(env, target):
    # java_import only generates the jdeps proto, it never fails the build on incomplete deps.
    assert_action = env.expect.that_target(target).action_named("ImportDepsChecker")
    assert_action.contains_flag_values([
        ("--checking_mode", "silence"),
        ("--rule_label", "//{package}:{name}"),
    ])

def _test_import_deps_checker_skipped_without_deps(name):
    util.helper_target(
        java_import,
        name = name + "/import-jar",
        jars = ["import.jar"],
    )

    analysis_test(
        name = name,
        impl = _test_import_deps_checker_skipped_without_deps_impl,
        target = name + "/import-jar",
    )

def _test_import_deps_checker_skipped_without_deps_impl(env, target):
    # Without deps or exports, the silenced check couldn't record any jar in the jdeps proto.
    env.expect.that_collection([action.mnemonic for action in target.actions]).not_contains(
        "ImportDepsChecker",
    )
    java_info_subject.from_target(env, target).compilation_args().compile_time_java_dependencies().contains_exactly([])

def java_import_tests(name):
    test_suite(
        name = name,
        tests = [
            _test_import_deps_checker_checking_mode,
            _test_import_deps_checker_skipped_without_deps,
        ],
    )
