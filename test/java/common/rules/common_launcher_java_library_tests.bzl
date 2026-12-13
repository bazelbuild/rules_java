"""Parameterized tests for java_library with --java_launcher"""

load("@bazel_features//:features.bzl", "bazel_features")
load("@rules_cc//cc:cc_library.bzl", "cc_library")
load("@rules_testing//lib:analysis_test.bzl", "analysis_test", "test_suite")
load("@rules_testing//lib:truth.bzl", "matching")
load("@rules_testing//lib:util.bzl", "util")
load("//java:java_import.bzl", "java_import")
load("//java:java_library.bzl", "java_library")
load("//java:java_plugin.bzl", "java_plugin")
load("//java/toolchains:java_runtime.bzl", "java_runtime")
load("//java/toolchains:java_toolchain.bzl", "java_toolchain")
load("//test/java/testutil:helper.bzl", "always_passes")
load("//test/java/testutil:java_info_subject.bzl", "java_info_subject")
load("//test/java/testutil:javac_action_subject.bzl", "javac_action_subject")
load("//test/java/testutil:mock_java_toolchain.bzl", "mock_java_toolchain")
load("//test/java/testutil:rules/custom_library_with_bootclasspath.bzl", "custom_bootclasspath")

def _test_java_library_rule_outputs(name):
    util.helper_target(
        java_library,
        name = name + "/test_lib",
        srcs = ["A.java"],
    )

    analysis_test(
        name = name,
        impl = _test_java_library_rule_outputs_impl,
        target = name + "/test_lib",
    )

def _test_java_library_rule_outputs_impl(env, target):
    env.expect.that_target(target).default_outputs().contains_exactly([
        "{package}/lib{name}.jar",
    ])

def _test_java_library_action_graph(name):
    util.helper_target(
        java_library,
        name = name + "/test_lib",
        srcs = [
            "Util.java",
            "Util2.java",
        ],
        javacopts = [
            "-g",
            "-encoding",
            "utf8",
        ],
    )

    analysis_test(
        name = name,
        impl = _test_java_library_action_graph_impl,
        target = name + "/test_lib",
    )

def _test_java_library_action_graph_impl(env, target):
    javac_action = javac_action_subject.of(env, target, "{package}/lib{name}.jar")
    javac_action.inputs().contains_at_least([
        "{package}/Util.java",
        "{package}/Util2.java",
    ])
    javac_action.javacopts().contains_at_least([
        "-g",
        "-encoding",
        "utf8",
    ])

def _test_java_library_deps_of_genrule_are_not_on_classpath(name):
    util.helper_target(
        java_library,
        name = name + "/root_dep",
        srcs = ["test.java"],
    )
    util.helper_target(
        native.genrule,
        name = name + "/has_java_dep",
        outs = [name + "_foo.jar"],
        cmd = "echo NOT EXECUTED",
        tools = [name + "/root_dep"],
    )
    util.helper_target(
        java_import,
        name = name + "/has_java_dep_import",
        jars = [name + "/has_java_dep"],
    )
    util.helper_target(
        java_library,
        name = name + "/library",
        srcs = ["dummy.java"],
        deps = [name + "/has_java_dep_import"],
    )

    analysis_test(
        name = name,
        impl = _test_java_library_deps_of_genrule_are_not_on_classpath_impl,
        target = name + "/library",
    )

def _test_java_library_deps_of_genrule_are_not_on_classpath_impl(env, target):
    expected_classpath = "{bin_path}/{package}/_ijar/{test_name}/has_java_dep_import/{package}/{test_name}_foo-ijar.jar"
    javac_action_subject.of(env, target, "{package}/lib{name}.jar").classpath().contains_exactly([expected_classpath])

def _test_java_library_compile_and_run_time_paths(name):
    util.helper_target(
        java_library,
        name = name + "/base",
        srcs = ["Base.java"],
    )
    util.helper_target(
        java_library,
        name = name + "/specialization",
        srcs = ["Specialization.java"],
        deps = [name + "/base"],
    )

    analysis_test(
        name = name,
        impl = _test_java_library_compile_and_run_time_paths_impl,
        targets = {
            "base": name + "/base",
            "specialization": name + "/specialization",
        },
    )

def _test_java_library_compile_and_run_time_paths_impl(env, targets):
    base_info = java_info_subject.from_target(env, targets.base)
    base_info.compilation_args().transitive_runtime_jars().contains_exactly(["{package}/lib{name}.jar"])
    base_info.compilation_args().transitive_compile_time_jars().contains_exactly(["{package}/lib{name}-hjar.jar"])
    base_info.compilation_args().compile_jars().contains_exactly(["{package}/lib{name}-hjar.jar"])

    base_jar = "{package}/lib{test_name}/base.jar"
    base_hjar = "{package}/lib{test_name}/base-hjar.jar"

    specialization_info = java_info_subject.from_target(env, targets.specialization)
    specialization_info.compilation_args().transitive_runtime_jars().contains_exactly([
        base_jar,
        "{package}/lib{name}.jar",
    ])
    specialization_info.compilation_args().transitive_compile_time_jars().contains_exactly([
        base_hjar,
        "{package}/lib{name}-hjar.jar",
    ])
    specialization_info.compilation_args().compile_jars().contains_exactly(["{package}/lib{name}-hjar.jar"])

def _test_java_library_files_to_compile(name):
    util.helper_target(
        java_library,
        name = name + "/lib",
        srcs = ["Lib.java"],
    )

    analysis_test(
        name = name,
        impl = _test_java_library_files_to_compile_impl,
        target = name + "/lib",
    )

def _test_java_library_files_to_compile_impl(env, target):
    env.expect.that_target(target).output_group("compilation_outputs").contains_exactly(["{package}/lib{name}.jar"])

def _test_java_library_runtime_deps_are_not_on_classpath(name):
    util.helper_target(
        java_library,
        name = name + "/runtime_java_dep",
        srcs = ["test.java"],
    )
    util.helper_target(
        java_library,
        name = name + "/compile_dep",
        srcs = ["compile.java"],
    )
    util.helper_target(
        java_library,
        name = name + "/depends_on_runtimedep",
        srcs = ["dummy.java"],
        runtime_deps = [name + "/runtime_java_dep"],
        deps = [name + "/compile_dep"],
    )

    analysis_test(
        name = name,
        impl = _test_java_library_runtime_deps_are_not_on_classpath_impl,
        target = name + "/depends_on_runtimedep",
    )

def _test_java_library_runtime_deps_are_not_on_classpath_impl(env, target):
    expected_compile = "{bin_path}/{package}/lib{test_name}/compile_dep-hjar.jar"
    javac_action_subject.of(env, target, "{package}/lib{name}.jar").classpath().contains_exactly([expected_compile])

def _test_java_library_runtime_deps_are_not_on_classpath_with_header_compilation(name):
    util.helper_target(
        java_library,
        name = name + "/runtime_java_dep",
        srcs = ["test.java"],
    )
    util.helper_target(
        java_library,
        name = name + "/compile_dep",
        srcs = ["compile.java"],
    )
    util.helper_target(
        java_library,
        name = name + "/depends_on_runtimedep",
        srcs = ["dummy.java"],
        runtime_deps = [name + "/runtime_java_dep"],
        deps = [name + "/compile_dep"],
    )

    analysis_test(
        name = name,
        config_settings = {
            "//command_line_option:java_header_compilation": True,
        },
        impl = _test_java_library_runtime_deps_are_not_on_classpath_with_header_compilation_impl,
        target = name + "/depends_on_runtimedep",
    )

def _test_java_library_runtime_deps_are_not_on_classpath_with_header_compilation_impl(env, target):
    expected_compile = "{bin_path}/{package}/lib{test_name}/compile_dep-hjar.jar"
    javac_action_subject.of(env, target, "{package}/lib{name}.jar").classpath().contains_exactly([expected_compile])

def _test_java_library_annotation_processing_using_javacopt(name):
    util.helper_target(
        java_library,
        name = name + "/to_be_processed",
        srcs = ["ToBeProcessed.java"],
        javacopts = ["-processor com.google.process.Processor"],
    )

    analysis_test(
        name = name,
        impl = _test_java_library_annotation_processing_using_javacopt_impl,
        target = name + "/to_be_processed",
    )

def _test_java_library_annotation_processing_using_javacopt_impl(env, target):
    javac_action = javac_action_subject.of(env, target, "{package}/lib{name}.jar")
    javac_action.argv().contains("--generated_sources_output")
    javac_action.generated_sources_output().contains("{bin_path}/{package}/lib{name}-gensrc.jar")
    javac_action.javacopts().contains("-processor")
    javac_action.javacopts().contains("com.google.process.Processor")

    # The compile action should have a gensrc jar output
    javac_action.outputs().contains("{package}/lib{name}-gensrc.jar")

    # The gensrc jar should be an input to the source jar action
    src_jar_action = env.expect.that_target(target).action_generating("{package}/lib{name}-src.jar")
    src_jar_action.inputs().contains("{package}/lib{name}-gensrc.jar")

def _test_java_library_javacopts_with_location_expansion(name):
    util.helper_target(
        java_library,
        name = name + "/patch",
        srcs = ["A.java"],
    )
    util.helper_target(
        java_library,
        name = name + "/lib",
        srcs = ["ToBeProcessed.java"],
        javacopts = ["--patch $(execpath " + name + "/patch)"],
        deps = [name + "/patch"],
    )

    analysis_test(
        name = name,
        impl = _test_java_library_javacopts_with_location_expansion_impl,
        target = name + "/lib",
    )

def _test_java_library_javacopts_with_location_expansion_impl(env, target):
    javac_action = javac_action_subject.of(env, target, "{package}/lib{name}.jar")
    javac_action.javacopts().contains_at_least([
        "--patch",
        "{bin_path}/{package}/lib{test_name}/patch.jar",
    ])

def _test_java_library_invalid_plugin(name):
    util.helper_target(
        java_library,
        name = name + "/not_a_plugin",
        srcs = ["NotAPlugin.java"],
    )
    util.helper_target(
        java_library,
        name = name + "/lib",
        srcs = ["Lib.java"],
        plugins = [name + "/not_a_plugin"],
    )

    analysis_test(
        name = name,
        expect_failure = True,
        impl = _test_java_library_invalid_plugin_impl,
        target = name + "/lib",
    )

def _test_java_library_invalid_plugin_impl(env, target):
    env.expect.that_target(target).failures().contains_predicate(
        matching.contains("does not have mandatory providers: 'JavaPluginInfo'"),
    )

def _test_java_library_plugin_with_runtime_deps(name):
    util.helper_target(
        java_library,
        name = name + "/runtime_lib",
        srcs = ["Runtime.java"],
    )
    util.helper_target(
        java_library,
        name = name + "/lib",
        srcs = ["Lib.java"],
        runtime_deps = [name + "/runtime_lib"],
    )
    util.helper_target(
        java_plugin,
        name = name + "/plugin",
        srcs = ["Plugin.java"],
        processor_class = "com.example.process.stuff",
        deps = [name + "/lib"],
    )
    util.helper_target(
        java_library,
        name = name + "/leaf_lib",
        srcs = ["LeafLib.java"],
        plugins = [name + "/plugin"],
    )

    analysis_test(
        name = name,
        impl = _test_java_library_plugin_with_runtime_deps_impl,
        target = name + "/leaf_lib",
    )

def _test_java_library_plugin_with_runtime_deps_impl(env, target):
    javac_action = javac_action_subject.of(env, target, "{package}/lib{name}.jar")
    javac_action.processorpath().contains_exactly_predicates([
        matching.str_matches("*/plugin.jar"),
        matching.str_matches("*/lib.jar"),
        matching.str_matches("*/runtime_lib.jar"),
    ])

def _test_java_library_source_jar_without_annotation_processing(name):
    util.helper_target(
        java_library,
        name = name + "/foo",
        srcs = ["Foo.java"],
    )

    analysis_test(
        name = name,
        impl = _test_java_library_source_jar_without_annotation_processing_impl,
        target = name + "/foo",
    )

def _test_java_library_source_jar_without_annotation_processing_impl(env, target):
    javac_action = javac_action_subject.of(env, target, "{package}/lib{name}.jar")
    javac_action.argv().not_contains("--generated_sources_output")
    javac_action.outputs().contains_exactly([
        "{package}/lib{name}.jar",
        "{package}/lib{name}.jdeps",
        "{package}/lib{name}-native-header.jar",
        "{package}/lib{name}.jar_manifest_proto",
    ])

    src_jar_action = javac_action_subject.of(env, target, "{package}/lib{name}-src.jar")
    src_jar_action.outputs().contains_exactly([
        "{package}/lib{name}-src.jar",
    ])

def _test_java_library_source_jars_with_source_jars(name):
    util.helper_target(
        java_library,
        name = name + "/beatit",
        srcs = [
            "Plugin.java",
            "Some.srcjar",
        ],
    )

    analysis_test(
        name = name,
        impl = _test_java_library_source_jars_with_source_jars_impl,
        target = name + "/beatit",
    )

def _test_java_library_source_jars_with_source_jars_impl(env, target):
    src_jar_action = javac_action_subject.of(env, target, "{package}/lib{name}-src.jar")
    src_jar_action.inputs().contains_at_least([
        "{package}/Plugin.java",
        "{package}/Some.srcjar",
    ])
    src_jar_action.sources().contains_exactly([
        "{package}/Some.srcjar",
    ])
    src_jar_action.resources().contains_predicate(
        matching.str_matches("*/Plugin.java:*rules/Plugin.java"),
    )

def _test_java_library_should_set_bootclasspath(name):
    boot_jar = util.empty_file(name + "/boot.jar")
    util.helper_target(
        custom_bootclasspath,
        name = name + "/mock_bootclasspath",
        bootclasspath = [boot_jar],
    )

    util.helper_target(
        java_runtime,
        name = name + "/runtime",
    )

    util.helper_target(
        java_toolchain,
        name = name + "/mock_toolchain_impl",
        bootclasspath = [name + "/mock_bootclasspath"],
        genclass = name + "/genclass",
        header_compiler = name + "/header_compiler",
        header_compiler_direct = name + "/header_compiler_direct",
        ijar = name + "/ijar",
        java_runtime = name + "/runtime",
        javabuilder = name + "/javabuilder",
        singlejar = name + "/singlejar",
    )
    util.helper_target(
        native.toolchain,
        name = name + "/toolchain",
        toolchain = name + "/mock_toolchain_impl",
        toolchain_type = "@bazel_tools//tools/jdk:toolchain_type",
    )
    util.helper_target(
        java_library,
        name = name + "/test_lib",
        srcs = ["A.java"],
    )

    analysis_test(
        name = name,
        config_settings = {
            "//command_line_option:extra_toolchains": [
                native.package_relative_label(name + "/toolchain"),
            ],
        },
        impl = _test_java_library_should_set_bootclasspath_impl,
        target = name + "/test_lib",
    )

def _test_java_library_should_set_bootclasspath_impl(env, target):
    javac_action = javac_action_subject.of(env, target, "{package}/lib{name}.jar")

    javac_action.bootclasspath().contains_exactly([
        "{bin_path}/{package}/{test_name}/boot.jar",
    ])

def _test_java_library_command_line_contains_target_label_and_rule_kind(name):
    util.helper_target(
        java_library,
        name = name + "/test_lib",
        srcs = ["A.java"],
    )

    analysis_test(
        name = name,
        impl = _test_java_library_command_line_contains_target_label_and_rule_kind_impl,
        target = name + "/test_lib",
    )

def _test_java_library_command_line_contains_target_label_and_rule_kind_impl(env, target):
    javac_action = javac_action_subject.of(env, target, "{package}/lib{name}.jar")
    javac_action.target_label().contains_exactly(["//{package}:{name}"])

def _test_java_library_propagates_native_libraries(name):
    util.helper_target(
        cc_library,
        name = name + "/native_deps1.so",
        srcs = ["a.cc"],
    )
    util.helper_target(
        java_library,
        name = name + "/lib_deps",
        srcs = ["B.java"],
        deps = [name + "/native_deps1.so"],
    )
    util.helper_target(
        cc_library,
        name = name + "/native_deps2.so",
        srcs = ["b.cc"],
    )
    util.helper_target(
        cc_library,
        name = name + "/native_rdeps1.so",
        srcs = ["c.cc"],
    )
    util.helper_target(
        java_library,
        name = name + "/lib_runtime_deps",
        srcs = ["C.java"],
        deps = [name + "/native_rdeps1.so"],
    )
    util.helper_target(
        cc_library,
        name = name + "/native_rdeps2.so",
        srcs = ["d.cc"],
    )
    util.helper_target(
        cc_library,
        name = name + "/native_exports1.so",
        srcs = ["e.cc"],
    )
    util.helper_target(
        java_library,
        name = name + "/lib_exports",
        srcs = ["D.java"],
        deps = [name + "/native_exports1.so"],
    )
    util.helper_target(
        cc_library,
        name = name + "/native_exports2.so",
        srcs = ["f.cc"],
    )
    util.helper_target(
        cc_library,
        name = name + "/native_data1.so",
        srcs = ["g.cc"],
    )
    util.helper_target(
        java_library,
        name = name + "/lib_data",
        srcs = ["E.java"],
        deps = [name + "/native_data1.so"],
    )
    util.helper_target(
        cc_library,
        name = name + "/native_data2.so",
        srcs = ["h.cc"],
    )
    util.helper_target(
        java_library,
        name = name + "/top",
        srcs = ["A.java"],
        data = [
            name + "/lib_data",
            name + "/native_data2.so",
        ],
        exports = [
            name + "/lib_exports",
            name + "/native_exports2.so",
        ],
        runtime_deps = [
            name + "/lib_runtime_deps",
            name + "/native_rdeps2.so",
        ],
        deps = [
            name + "/lib_deps",
            name + "/native_deps2.so",
        ],
    )

    analysis_test(
        name = name,
        impl = _test_java_library_propagates_native_libraries_impl,
        target = name + "/top",
    )

def _test_java_library_propagates_native_libraries_impl(env, target):
    java_info_subject.from_target(env, target).transitive_native_libraries().static_libraries().contains_exactly_predicates([
        # Windows platforms use .lib extension for static libraries.
        matching.is_in(["libnative_rdeps2.so.a", "native_rdeps2.so.lib"]),
        matching.is_in(["libnative_exports2.so.a", "native_exports2.so.lib"]),
        matching.is_in(["libnative_deps2.so.a", "native_deps2.so.lib"]),
        matching.is_in(["libnative_rdeps1.so.a", "native_rdeps1.so.lib"]),
        matching.is_in(["libnative_exports1.so.a", "native_exports1.so.lib"]),
        matching.is_in(["libnative_deps1.so.a", "native_deps1.so.lib"]),
    ])

def _test_java_library_gen_source_no_processor_names(name):
    util.helper_target(
        java_plugin,
        name = name + "/plugin",
        srcs = ["AnnotationProcessor.java"],
    )
    util.helper_target(
        java_library,
        name = name + "/to_be_processed",
        srcs = ["ToBeProcessed.java"],
        plugins = [name + "/plugin"],
    )

    analysis_test(
        name = name,
        impl = _test_java_library_gen_source_no_processor_names_impl,
        target = name + "/to_be_processed",
    )

def _test_java_library_gen_source_no_processor_names_impl(env, target):
    javac_action = javac_action_subject.of(env, target, "{package}/lib{name}.jar")

    # The compile action should not have a gensrc jar output even though it has a plugin,
    # since the plugin doesn't define a processor.
    javac_action.outputs().contains_exactly([
        "{package}/lib{name}.jar",
        "{package}/lib{name}.jdeps",
        "{package}/lib{name}-native-header.jar",
        "{package}/lib{name}.jar_manifest_proto",
    ])

def _test_java_library_compilation_info_provider(name):
    util.helper_target(
        mock_java_toolchain,
        name = name + "/toolchain",
        bootclasspath = [name + "/boot.jar"],
    )

    util.helper_target(
        java_library,
        name = name + "/test_lib",
        srcs = ["A.java"],
    )

    analysis_test(
        name = name,
        config_settings = {
            "//command_line_option:extra_toolchains": [
                native.package_relative_label(name + "/toolchain"),
            ],
        },
        impl = _test_java_library_compilation_info_provider_impl,
        target = name + "/test_lib",
    )

def _test_java_library_compilation_info_provider_impl(env, target):
    java_info_subject.from_target(env, target).compilation_info().boot_classpath().contains_exactly([
        "{package}/{test_name}/boot.jar",
    ])

def _test_java_library_native_header_outputs(name):
    util.helper_target(
        java_library,
        name = name + "/jni",
        srcs = [
            "Bar.java",
            "Foo.java",
        ],
    )

    analysis_test(
        name = name,
        impl = _test_java_library_native_header_outputs_impl,
        target = name + "/jni",
    )

def _test_java_library_native_header_outputs_impl(env, target):
    javac_action = javac_action_subject.of(env, target, "{package}/lib{name}.jar")
    javac_action.native_header_output().contains_exactly([
        "{bin_path}/{package}/lib{name}-native-header.jar",
    ])
    javac_action.outputs().contains("{package}/lib{name}-native-header.jar")
    java_info_subject.from_target(env, target).outputs().native_headers().contains_exactly([
        "{package}/lib{name}-native-header.jar",
    ])

def _test_java_library_module_javacopts(name):
    analysis_test(
        name = name,
        impl = _test_java_library_module_javacopts_impl,
        target = "//test/java/common/rules:module_javacopts_helper",
    )

def _test_java_library_module_javacopts_impl(env, target):
    javac_action = javac_action_subject.of(env, target, "{package}/lib{name}.jar")
    javac_action.javacopts().contains_at_least([
        "--add-exports=export/one=ALL-UNNAMED",
        "--add-exports=export/two=ALL-UNNAMED",
    ])

    java_info = java_info_subject.from_target(env, target)
    java_info.module_flags().add_exports().contains_exactly([
        "export/one",
        "export/two",
    ])
    java_info.module_flags().add_opens().contains_exactly([
        "open/one",
        "open/two",
    ])

def _test_java_library_forwarded_deps(name):
    util.helper_target(
        java_library,
        name = name + "/a",
        srcs = ["a.java"],
    )
    util.helper_target(
        java_library,
        name = name + "/b1",
        exports = [name + "/a"],
    )
    util.helper_target(
        java_library,
        name = name + "/b2",
        exports = [name + "/a"],
    )
    util.helper_target(
        java_library,
        name = name + "/c1",
        srcs = ["c1.java"],
        deps = [name + "/b1"],
    )
    util.helper_target(
        java_library,
        name = name + "/c2",
        srcs = ["c2.java"],
        deps = [name + "/b2"],
    )

    analysis_test(
        name = name,
        impl = _test_java_library_forwarded_deps_impl,
        targets = {
            "a": name + "/a",
            "c1": name + "/c1",
            "c2": name + "/c2",
        },
    )

def _test_java_library_forwarded_deps_impl(env, targets):
    a_info = java_info_subject.from_target(env, targets.a)
    c1_info = java_info_subject.from_target(env, targets.c1)
    c2_info = java_info_subject.from_target(env, targets.c2)

    a_jars = a_info.compilation_args().actual.compile_jars.to_list()
    c1_info.compilation_info().compilation_classpath().contains_at_least(a_jars)
    c2_info.compilation_info().compilation_classpath().contains_at_least(a_jars)

# Regression test for b/5773894
def _test_java_library_transitive_strict_deps(name):
    if not bazel_features.rules.analysis_tests_can_transition_on_experimental_incompatible_flags:
        always_passes(name)
        return

    util.helper_target(
        java_library,
        name = name + "/c",
        srcs = ["C.java"],
    )
    util.helper_target(
        java_library,
        name = name + "/b",
        srcs = ["B.java"],
        deps = [name + "/c"],
    )
    util.helper_target(
        java_library,
        name = name + "/a",
        exports = [name + "/b"],
    )

    analysis_test(
        name = name,
        config_settings = {
            "//command_line_option:experimental_strict_java_deps": "ERROR",
        },
        impl = _test_java_library_transitive_strict_deps_impl,
        target = name + "/a",
    )

def _test_java_library_transitive_strict_deps_impl(env, target):
    a_info = java_info_subject.from_target(env, target)
    a_info.compilation_args().compile_jars().contains_exactly([
        "{package}/lib{test_name}/b-hjar.jar",
    ])

def _test_java_library_emit_output_deps(name):
    util.helper_target(
        java_library,
        name = name + "/b",
        srcs = ["B.java"],
    )
    util.helper_target(
        java_library,
        name = name + "/a",
        exports = [name + "/b"],
    )
    util.helper_target(
        java_library,
        name = name + "/c",
        resources = ["c.txt"],
    )

    analysis_test(
        name = name,
        config_settings = {
            "//command_line_option:java_deps": True,
        },
        impl = _test_java_library_emit_output_deps_impl,
        targets = {
            "a": name + "/a",
            "b": name + "/b",
            "c": name + "/c",
        },
    )

def _test_java_library_emit_output_deps_impl(env, targets):
    javac_action_subject.of(env, targets.b, "{package}/lib{name}.jar").outputs().contains(
        "{package}/lib{name}.jdeps",
    )

    javac_action_subject.of(env, targets.c, "{package}/lib{name}-class.jar").outputs().contains_exactly([
        "{package}/lib{name}-class.jar",
        "{package}/lib{name}-native-header.jar",
        "{package}/lib{name}.jar_manifest_proto",
    ])

    a_action = env.expect.that_target(targets.a).action_generating("{package}/lib{name}.jar")
    a_action.mnemonic().equals("Symlink")
    a_action.outputs().contains_exactly([
        "{package}/lib{name}.jar",
    ])

def _test_empty_java_library_symlinks_empty_jar(name):
    util.helper_target(
        java_plugin,
        name = name + "/plugin",
        srcs = ["Plugin.java"],
        processor_class = "com.example.Proc",
    )
    util.helper_target(
        java_library,
        name = name + "/dep",
        srcs = ["Dep.java"],
    )
    util.helper_target(
        java_library,
        name = name + "/empty",
        exported_plugins = [name + "/plugin"],
        neverlink = True,
        exports = [name + "/dep"],
    )

    analysis_test(
        name = name,
        impl = _test_empty_java_library_symlinks_empty_jar_impl,
        target = name + "/empty",
    )

def _test_empty_java_library_symlinks_empty_jar_impl(env, target):
    class_jar_action = env.expect.that_target(target).action_generating("{package}/lib{name}.jar")
    class_jar_action.mnemonic().equals("Symlink")
    class_jar_action.inputs().has_size(1)
    class_jar_action.inputs().contains_predicate(
        matching.file_path_matches("*_empty.jar"),
    )

    src_jar_action = env.expect.that_target(target).action_generating("{package}/lib{name}-src.jar")
    src_jar_action.mnemonic().equals("Symlink")
    src_jar_action.inputs().has_size(1)
    src_jar_action.inputs().contains_predicate(
        matching.file_path_matches("*_empty.jar"),
    )

    assert_java_info = java_info_subject.from_target(env, target)
    assert_java_info.runtime_output_jars().contains_exactly([])
    assert_java_info.compilation_args().transitive_runtime_jars().contains_exactly([])
    assert_java_info.compilation_args().compile_jars().contains_exactly([
        "{package}/lib{test_name}/dep-hjar.jar",
    ])
    assert_java_info.plugins().processor_classes().contains_exactly([
        "com.example.Proc",
    ])
    assert_output = assert_java_info.java_outputs().singleton()
    assert_output.class_jar().short_path_equals("{package}/lib{name}.jar")
    assert_output.source_jars().contains_exactly(["{package}/lib{name}-src.jar"])
    assert_output.compile_jar().equals(None)
    assert_output.jdeps().equals(None)
    assert_output.compile_jdeps().equals(None)
    assert_output.manifest_proto().equals(None)
    assert_output.native_headers_jar().short_path_equals("{package}/lib{name}.jar")
    assert_java_info.outputs().native_headers().contains_exactly([
        "{package}/lib{name}.jar",
    ])

def _test_java_library_deps_without_srcs(name):
    util.helper_target(
        java_library,
        name = name + "/b",
        srcs = ["B.java"],
    )
    util.helper_target(
        java_library,
        name = name + "/a",
        deps = [name + "/b"],
    )

    analysis_test(
        name = name,
        expect_failure = True,
        impl = _test_java_library_deps_without_srcs_impl,
        target = name + "/a",
    )

def _test_java_library_deps_without_srcs_impl(env, target):
    env.expect.that_target(target).failures().contains_predicate(
        matching.contains("deps not allowed without srcs"),
    )

def _test_dependency_artifacts_with_exports(name):
    if not bazel_features.rules.analysis_tests_can_transition_on_experimental_incompatible_flags:
        always_passes(name)
        return

    util.helper_target(
        java_library,
        name = name + "/e",
        srcs = ["E.java"],
    )
    util.helper_target(
        java_library,
        name = name + "/d",
        srcs = ["D.java"],
    )
    util.helper_target(
        java_library,
        name = name + "/c",
        srcs = ["C.java"],
        exports = [name + "/e"],
    )
    util.helper_target(
        java_library,
        name = name + "/b",
        exports = [name + "/d"],
    )
    util.helper_target(
        java_library,
        name = name + "/a",
        srcs = ["A.java"],
        deps = [
            name + "/b",
            name + "/c",
            name + "/d",
        ],
    )

    analysis_test(
        name = name,
        config_settings = {
            "//command_line_option:experimental_java_classpath": "javabuilder",
        },
        impl = _test_dependency_artifacts_with_exports_impl,
        target = name + "/a",
    )

def _test_dependency_artifacts_with_exports_impl(env, target):
    javac_action = javac_action_subject.of(env, target, "{package}/lib{name}.jar")
    javac_action.deps_artifacts().contains_exactly([
        "{bin_path}/{package}/lib{test_name}/c-hjar.jdeps",
        "{bin_path}/{package}/lib{test_name}/d-hjar.jdeps",
        "{bin_path}/{package}/lib{test_name}/e-hjar.jdeps",
    ])

def _test_exports_are_indirect_not_direct(name):
    util.helper_target(
        java_library,
        name = name + "/a",
        srcs = ["a.java"],
    )
    util.helper_target(
        java_library,
        name = name + "/b",
        srcs = ["b.java"],
        exports = [name + "/a"],
    )
    util.helper_target(
        java_library,
        name = name + "/c",
        srcs = ["c.java"],
        deps = [name + "/b"],
    )

    analysis_test(
        name = name,
        impl = _test_exports_are_indirect_not_direct_impl,
        targets = {
            "b": name + "/b",
            "c": name + "/c",
        },
    )

def _test_exports_are_indirect_not_direct_impl(env, targets):
    b_info = java_info_subject.from_target(env, targets.b)
    c_info = java_info_subject.from_target(env, targets.c)

    b_info.compilation_info().compilation_classpath().contains_exactly([])

    c_info.compilation_info().compilation_classpath().contains_at_least_predicates([
        matching.file_basename_equals("a-hjar.jar"),
        matching.file_basename_equals("b-hjar.jar"),
    ])

def _test_exports_runfiles(name):
    util.helper_target(
        java_library,
        name = name + "/a",
        srcs = ["a.java"],
        data = ["data.txt"],
    )
    util.helper_target(
        java_library,
        name = name + "/b",
        srcs = ["b.java"],
        exports = [name + "/a"],
    )

    analysis_test(
        name = name,
        impl = _test_exports_runfiles_impl,
        target = name + "/b",
    )

def _test_exports_runfiles_impl(env, target):
    env.expect.that_target(target).runfiles().contains_exactly([
        "{workspace}/{package}/data.txt",
        "{workspace}/{package}/lib{test_name}/a.jar",
        "{workspace}/{package}/lib{test_name}/b.jar",
    ])

def _test_exports_collect_source_jars(name):
    util.helper_target(
        java_library,
        name = name + "/exp",
        srcs = ["C.java"],
    )
    util.helper_target(
        java_library,
        name = name + "/lib",
        srcs = ["B.java"],
        exports = [name + "/exp"],
    )
    util.helper_target(
        java_library,
        name = name + "/a",
        srcs = ["A.java"],
        deps = [name + "/lib"],
    )

    analysis_test(
        name = name,
        impl = _test_exports_collect_source_jars_impl,
        target = name + "/a",
    )

def _test_exports_collect_source_jars_impl(env, target):
    java_info_subject.from_target(env, target).transitive_source_jars().contains_exactly([
        "{package}/lib{test_name}/a-src.jar",
        "{package}/lib{test_name}/lib-src.jar",
        "{package}/lib{test_name}/exp-src.jar",
    ])

def _test_exported_plugins_are_inherited(name):
    util.helper_target(
        java_plugin,
        name = name + "/plugin",
        srcs = ["Plugin.java"],
        processor_class = "com.example.process.stuff",
    )
    util.helper_target(
        java_library,
        name = name + "/exporting_lib",
        srcs = ["ExportingLib.java"],
        exported_plugins = [name + "/plugin"],
    )
    util.helper_target(
        java_library,
        name = name + "/consuming_lib",
        srcs = ["ConsumingLib.java"],
        deps = [name + "/exporting_lib"],
    )
    util.helper_target(
        java_library,
        name = name + "/leaf_lib",
        srcs = ["LeafLib.java"],
        deps = [name + "/consuming_lib"],
    )

    analysis_test(
        name = name,
        impl = _test_exported_plugins_are_inherited_impl,
        targets = {
            "consuming": name + "/consuming_lib",
            "leaf": name + "/leaf_lib",
        },
    )

def _test_exported_plugins_are_inherited_impl(env, targets):
    # libconsuming_lib should include the plugin, since it directly depends on exporting_lib
    javac_action_subject.of(
        env,
        targets.consuming,
        "{package}/lib{test_name}/consuming_lib.jar",
    ).processors().contains_exactly(["com.example.process.stuff"])

    # but libleaf_lib should not, because its dependency is transitive.
    javac_action_subject.of(
        env,
        targets.leaf,
        "{package}/lib{test_name}/leaf_lib.jar",
    ).processors().contains_exactly([])

def _test_exported_plugins_are_propagated_through_exports(name):
    util.helper_target(
        java_plugin,
        name = name + "/plugin",
        srcs = ["Plugin.java"],
        processor_class = "com.example.process.stuff",
    )
    util.helper_target(
        java_library,
        name = name + "/exporting_plugins_lib",
        srcs = ["ExportingLib.java"],
        exported_plugins = [name + "/plugin"],
    )
    util.helper_target(
        java_library,
        name = name + "/exporting_lib",
        srcs = ["ExportingLib.java"],
        exports = [name + "/exporting_plugins_lib"],
    )
    util.helper_target(
        java_library,
        name = name + "/consuming_lib",
        srcs = ["ConsumingLib.java"],
        exports = [name + "/exporting_lib"],
        deps = [name + "/exporting_lib"],
    )
    util.helper_target(
        java_library,
        name = name + "/leaf_lib",
        srcs = ["LeafLib.java"],
        deps = [name + "/consuming_lib"],
    )

    analysis_test(
        name = name,
        impl = _test_exported_plugins_are_propagated_through_exports_impl,
        targets = {
            "exporting": name + "/exporting_lib",
            "consuming": name + "/consuming_lib",
            "leaf": name + "/leaf_lib",
        },
    )

def _test_exported_plugins_are_propagated_through_exports_impl(env, targets):
    # libexporting_lib should not include the plugin, only export it further.
    javac_action_subject.of(
        env,
        targets.exporting,
        "{package}/lib{test_name}/exporting_lib.jar",
    ).processors().contains_exactly([])

    # libconsuming_lib should pick up the plugin through the export on exporting_lib.
    javac_action_subject.of(
        env,
        targets.consuming,
        "{package}/lib{test_name}/consuming_lib.jar",
    ).processors().contains_exactly(["com.example.process.stuff"])

    # libleaf_lib should pick up the plugin through the (transitive) export on exporting_lib.
    javac_action_subject.of(
        env,
        targets.leaf,
        "{package}/lib{test_name}/leaf_lib.jar",
    ).processors().contains_exactly(["com.example.process.stuff"])

def java_library_launcher_tests(name):
    test_suite(
        name = name,
        tests = [
            _test_java_library_rule_outputs,
            _test_java_library_action_graph,
            _test_java_library_deps_of_genrule_are_not_on_classpath,
            _test_java_library_compile_and_run_time_paths,
            _test_java_library_files_to_compile,
            _test_java_library_runtime_deps_are_not_on_classpath,
            _test_java_library_runtime_deps_are_not_on_classpath_with_header_compilation,
            _test_java_library_propagates_native_libraries,
            _test_java_library_gen_source_no_processor_names,
            _test_java_library_annotation_processing_using_javacopt,
            _test_java_library_javacopts_with_location_expansion,
            _test_java_library_invalid_plugin,
            _test_java_library_plugin_with_runtime_deps,
            _test_java_library_source_jar_without_annotation_processing,
            _test_java_library_source_jars_with_source_jars,
            _test_java_library_should_set_bootclasspath,
            _test_java_library_command_line_contains_target_label_and_rule_kind,
            _test_java_library_compilation_info_provider,
            _test_java_library_native_header_outputs,
            _test_java_library_module_javacopts,
            _test_java_library_forwarded_deps,
            _test_java_library_transitive_strict_deps,
            _test_java_library_emit_output_deps,
            _test_empty_java_library_symlinks_empty_jar,
            _test_java_library_deps_without_srcs,
            _test_dependency_artifacts_with_exports,
            _test_exports_are_indirect_not_direct,
            _test_exports_runfiles,
            _test_exports_collect_source_jars,
            _test_exported_plugins_are_inherited,
            _test_exported_plugins_are_propagated_through_exports,
        ],
    )
