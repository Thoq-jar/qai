MIN_COMPILER_VERSION :: Version_Info.{ major = 0, minor = 3, micro = 1  };
MAX_COMPILER_VERSION :: Version_Info.{ major = 0, minor = 3, micro = 99 };

JAISON_DIRECTORY :: "modules/Jaison";
JAISON_PATCHES :: string.[
    "jaison_write_variant.patch",
    "jaison_parse_variant.patch",
];

BUILD_DIRECTORY_DEBUG   :: "build_debug";
BUILD_DIRECTORY_RELEASE :: "build_release";

NATIVE_LIBRARIES_WINDOWS :: string.["SDL/windows/SDL2.dll", "ImGui/windows/ImGui.dll"];
NATIVE_LIBRARIES_LINUX   :: string.["SDL/linux/libSDL2.so", "ImGui/linux/ImGui.so"];
NATIVE_LIBRARIES_MACOS   :: string.["SDL/macos/libSDL2.dylib", "ImGui/macos/ImGui.dylib"];

#run,stallable build();

build :: () {
    check_compiler_version();

    options := get_build_options();
    options.minimum_os_version = .{27, 2};
    options.temporary_storage_size = 4 * 1024 * 1024;
    arguments := options.compile_time_command_line;

    import_path: [..] string;
    array_add(*import_path, "src");
    array_add(*import_path, "modules");
    array_add(*import_path, ..options.import_path);
    options.import_path = import_path;

    set_build_options_dc(.{do_output=false});
    set_working_directory(#filepath);

    if array_find(arguments, "setup") {
        setup(options.os_target);
        return;
    }

    optimized := false;
    set_optimization(*options, .DEBUG);
    options.arithmetic_overflow_check = .FATAL;
    build_directory := BUILD_DIRECTORY_DEBUG;
    options.output_executable_name = "qai";
    options.backend = .X64;
    if options.os_target == .MACOS  options.backend = .LLVM;

    for argument: arguments {
        if argument == {
          case "release";
            optimized = true;
            build_directory = BUILD_DIRECTORY_RELEASE;
            set_optimization(*options, .OPTIMIZED);
            options.llvm_options.enable_split_modules = false;
            options.array_bounds_check = .ON;
            options.null_pointer_check = .ON;
            options.arithmetic_overflow_check = .OFF;
            options.stack_trace = false;
            options.backend = .LLVM;
          case "debug";
          case "no_output";
            options.output_type = .NO_OUTPUT;
          case;
            compiler_report(tprint("Command-line argument #%, '%', is invalid. Valid options are: 'setup', 'debug', 'release', 'no_output'.\n", it_index+1, argument));
        }
    }

    options.output_path = build_directory;
    make_directory_if_it_does_not_exist(build_directory);
    copy_native_libraries(options.os_target, build_directory, overwrite = false);

    workspace := compiler_create_workspace(options.output_executable_name);
    set_build_options(options, workspace);
    success:, plugins_to_create:, arguments = parse_plugin_arguments(arguments);
    if !success {
        compiler_report("Failed to parse plugin arguments.\n");
        exit(1);
    }

    intercept_flags: Intercept_Flags;
    compiler_begin_intercept(workspace, intercept_flags);

    add_build_file("src/main.jai", workspace);

    failed := false;
    while true {
        message := compiler_wait_for_message();
        if message.workspace != workspace continue;

        if message.kind == {
            case .PHASE;
                phase_message := cast(*Message_Phase) message;
                if phase_message.phase == {
                    case .ALL_TARGET_CODE_BUILT;
                        if options.output_type == .NO_OUTPUT  exit(0);

                    case .READY_FOR_CUSTOM_LINK_COMMAND;
                        break;
                }

            case .COMPLETE;
                complete_message := cast(*Message_Complete) message;
                if complete_message.error_code == .COMPILATION_FAILED then failed = true;
                break;
        }
    }

    compiler_end_intercept(workspace);
}

setup :: (os_target: Operating_System_Tag) {
    submodule_result := run_command("git", "submodule", "update", "--init", "--recursive", capture_and_return_output = true);
    if !exited_successfully(submodule_result) fail("Failed to initialize submodules.");

    for JAISON_PATCHES apply_jaison_patch(it);

    for string.[BUILD_DIRECTORY_DEBUG, BUILD_DIRECTORY_RELEASE] {
        make_directory_if_it_does_not_exist(it);
        copy_native_libraries(os_target, it, overwrite = true);
    }

    print("Setup complete.\n");
}

copy_native_libraries :: (os_target: Operating_System_Tag, build_directory: string, overwrite: bool) {
    modules_directory := tprint("%/modules", compiler_get_base_path());

    for native_libraries_for(os_target) {
        destination := tprint("%/%", build_directory, path_filename(it));
        if !overwrite && file_exists(destination) continue;

        source := tprint("%/%", modules_directory, it);
        if !copy_file(source, destination) fail(tprint("Failed to copy native library '%' to '%'.", source, destination));
        print("Copied: % -> %\n", path_filename(it), build_directory);
    }
}

native_libraries_for :: (os_target: Operating_System_Tag) -> [] string {
    if os_target == {
        case .WINDOWS; return NATIVE_LIBRARIES_WINDOWS;
        case .LINUX;   return NATIVE_LIBRARIES_LINUX;
        case .MACOS;   return NATIVE_LIBRARIES_MACOS;
    }

    compiler_report(tprint("No native libraries known for target OS '%'.", os_target), mode = .WARNING);
    return .[];
}

apply_jaison_patch :: (patch_name: string) {
    patch_path := tprint("../../patches/%", patch_name);

    reverse_check_result := run_command("git", "-C", JAISON_DIRECTORY, "apply", "--reverse", "--check", patch_path, capture_and_return_output = true);
    if exited_successfully(reverse_check_result) {
        print("Already applied: %\n", patch_name);
        return;
    }

    apply_result := run_command("git", "-C", JAISON_DIRECTORY, "apply", patch_path);
    if !exited_successfully(apply_result) fail(tprint("Failed to apply patch: %", patch_name));
    print("Applied: %\n", patch_name);
}

exited_successfully :: (result: Process_Result) -> bool {
    return result.type == .EXITED && result.exit_code == 0;
}

check_compiler_version :: () {
    version_info: Version_Info;
    version_string := compiler_get_version_info(*version_info);

    minimum_version_string := tprint("%.%.%", MIN_COMPILER_VERSION.major, MIN_COMPILER_VERSION.minor, MIN_COMPILER_VERSION.micro);
    maximum_version_string := tprint("%.%.%", MAX_COMPILER_VERSION.major, MAX_COMPILER_VERSION.minor, MAX_COMPILER_VERSION.micro);

    if version_less(version_info, MIN_COMPILER_VERSION) {
        error := tprint("Compiler version '%' is below the minimum required version '%'", version_string, minimum_version_string);
        compiler_report(error);
    }

    if version_less(MAX_COMPILER_VERSION, version_info) {
        error := tprint("Compiler version '%' is above the maximum supported version '%'", version_string, maximum_version_string);
        compiler_report(error);
    }
}

version_less :: (a: Version_Info, b: Version_Info) -> bool {
    if a.major != b.major return a.major < b.major;
    if a.minor != b.minor return a.minor < b.minor;
    return a.micro < b.micro;
}

fail :: (message: string) {
    log_error("%", message);
    exit(1);
}

#import "Compiler";
#import "Basic";
#import "File";
#import "File_Utilities";
#import "Metaprogram_Plugins";
#import "Process";
#import "String";
