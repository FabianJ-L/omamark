QT += core gui qml quick quickcontrols2 testlib
CONFIG += c++17 testcase
TARGET = omamark_tests
TEMPLATE = app

INCLUDEPATH += ../src
DEFINES += SOURCE_DIR=\\\"$$PWD/..\\\"

HEADERS += ../src/backend.h ../src/theme.h ../src/translator.h
RESOURCES += ../src/resources.qrc
SOURCES += omamark_tests.cpp ../src/backend.cpp ../src/theme.cpp ../src/translator.cpp
