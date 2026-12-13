MIN_COMPILER_VERSION :: Version_Info.{ major = 0, minor = 3, micro = 1  };
MAX_COMPILER_VERSION :: Version_Info.{ major = 0, minor = 3, micro = 99 };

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

    optimized := false;
    set_optimization(*options, .DEBUG);
    options.arithmetic_overflow_check = .FATAL;
    build_directory := "build_debug";
    options.output_executable_name = "qai";
    options.backend = .X64;

    for argument: arguments {
        if argument == {
          case "release";
            optimized = true;
            build_directory = "build_release";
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
            compiler_report(tprint("Command-line argument #%, '%', is invalid. Valid options are: 'debug', 'release'.\n", it_index+1, argument));
        }
    }

    options.output_path = build_directory;
    make_directory_if_it_does_not_exist(build_directory);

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
#import "Metaprogram_Plugins";
