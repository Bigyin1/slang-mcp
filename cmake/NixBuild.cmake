# The flake provides the compiler, SDK, tools and unpacked dependency trees.
set(SLANG_MCP_USE_XCRUN OFF)
set(FETCHCONTENT_FULLY_DISCONNECTED ON)
file(GLOB nix_sources LIST_DIRECTORIES TRUE "$ENV{SLANG_MCP_DEPENDENCIES}/*")
foreach(source IN LISTS nix_sources)
    get_filename_component(name "${source}" NAME)
    string(TOUPPER "${name}" name)
    set("FETCHCONTENT_SOURCE_DIR_${name}" "${source}" CACHE PATH "Nix source for ${name}")
endforeach()

# The CMake hook supplies the stdenv ar and ranlib. ThinLTO needs the
# archiver and indexer matching the Clang that emitted the bitcode.
find_program(nix_ar NAMES llvm-ar REQUIRED)
find_program(nix_ranlib NAMES llvm-ranlib REQUIRED)
set(CMAKE_AR "${nix_ar}" CACHE FILEPATH "LLVM archiver for Nix builds" FORCE)
set(CMAKE_RANLIB "${nix_ranlib}" CACHE FILEPATH "LLVM archive indexer for Nix builds" FORCE)
if(CMAKE_HOST_APPLE)
    find_program(nix_linker NAMES ld64.lld REQUIRED)
else()
    find_program(nix_linker NAMES ld.lld REQUIRED)
endif()
string(APPEND CMAKE_EXE_LINKER_FLAGS_INIT " -fuse-ld=${nix_linker}")
