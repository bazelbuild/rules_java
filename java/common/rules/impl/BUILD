load("@bazel_skylib//:bzl_library.bzl", "bzl_library")

package(
    default_applicable_licenses = ["@rules_java//:license"],
    default_visibility = ["//visibility:public"],
)

filegroup(
    name = "srcs",
    srcs = glob(["**"]),
    visibility = ["//java/common/rules:__pkg__"],
)

bzl_library(
    name = "impl",
    srcs = glob(
        ["*.bzl"],
        exclude = ["java_helper.bzl"],
    ),
    visibility = ["//java:__subpackages__"],
    deps = [
        ":java_helper_bzl",
        "//java/common:proguard_spec_info_bzl",
        "//java/common/rules:android_lint_bzl",
        "//java/private:boot_class_path_info_bzl",
        "//java/private:internals",
        "//java/private:java_info_bzl",
        "@rules_cc//cc/common:cc_helper_bzl",
    ],
)

bzl_library(
    name = "java_helper_bzl",
    srcs = ["java_helper.bzl"],
    visibility = ["//java:__subpackages__"],
    deps = [
        "//java/common:semantics_bzl",
        "//java/common/rules:java_helper_bzl",
        "@bazel_skylib//lib:paths",
        "@rules_cc//cc:find_cc_toolchain_bzl",
        "@rules_cc//cc/common:cc_common",
    ],
)

filegroup(
    name = "for_bazel_tests",
    testonly = 1,
    srcs = [
        "BUILD",
        ":impl",
    ],
    visibility = ["//java/common/rules:__pkg__"],
)
