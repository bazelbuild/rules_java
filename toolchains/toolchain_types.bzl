# Copyright 2026 The Bazel Authors. All rights reserved.
#
# Licensed under the Apache License, Version 2.0 (the "License");
# you may not use this file except in compliance with the License.
# You may obtain a copy of the License at
#
#    http://www.apache.org/licenses/LICENSE-2.0
#
# Unless required by applicable law or agreed to in writing, software
# distributed under the License is distributed on an "AS IS" BASIS,
# WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
# See the License for the specific language governing permissions and
# limitations under the License.
"""The Java toolchain types that aren't aliases.

Depending on the Bazel version, either the types in //toolchains or those in
@bazel_tools//tools/jdk are aliases (see //toolchains:BUILD). A toolchain can
be looked up by the actual type no matter which label the rule requested it
with, but by an alias only if the rule used that alias.
"""

load("@bazel_features//:features.bzl", "bazel_features")

visibility(["//java/...", "//toolchains/..."])

# Keep in sync with //toolchains:BUILD.
JAVA_TOOLCHAIN_TYPE = Label("//toolchains:toolchain_type") if bazel_features.java._toolchain_type_in_rules_java else Label("@bazel_tools//tools/jdk:toolchain_type")
JAVA_RUNTIME_TOOLCHAIN_TYPE = Label("//toolchains:runtime_toolchain_type") if bazel_features.java._toolchain_type_in_rules_java else Label("@bazel_tools//tools/jdk:runtime_toolchain_type")
JAVA_BOOTSTRAP_RUNTIME_TOOLCHAIN_TYPE = Label("//toolchains:bootstrap_runtime_toolchain_type") if bazel_features.java._toolchain_type_in_rules_java else Label("@bazel_tools//tools/jdk:bootstrap_runtime_toolchain_type")
