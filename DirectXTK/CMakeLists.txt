cmake_minimum_required(VERSION 3.0)
project(DirectXTK)

include_directories("${CMAKE_CURRENT_SOURCE_DIR}/includes" "${CMAKE_CURRENT_SOURCE_DIR}/../directx")
aux_source_directory("${CMAKE_CURRENT_SOURCE_DIR}/sources" ALL_LIB_SOURCES)

add_library(DirectXTK STATIC ${ALL_LIB_SOURCES})

