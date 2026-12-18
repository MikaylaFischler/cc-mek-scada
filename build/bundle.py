import json
import os
import subprocess
import zlib

path_prefix = "./_minified/"

# control styling of app_files text
PRETTY_EN = False

# get git build info
build = subprocess.check_output(["git", "describe", "--tags"]).strip().decode('UTF-8')

# list files in a directory
def list_files(path):
    list = []

    for (root, dirs, files) in os.walk(path):
        for f in files:
            list.append((root[2:] + "/" + f).replace('\\','/'))

    return list

# compress files for bundling
def compress(text):
    return zlib.compress(text.encode('UTF-8'), 9)

# recursively compress files
def compress_recursive(path):
    list = {}

    for item in os.listdir(path):
        item_path = path + '/' + item

        if os.path.isfile(item_path):
            handle = open(item_path, 'r')
            list[item] = compress(handle.read())
            handle.close()
        else:
            list[item] = compress_recursive(item_path)

    return list

# compress listed files
def compress_files(files):
    list = {}

    for item in files:
        item_path = path_prefix + './' + item

        handle = open(item_path, 'r')
        list[item] = compress(handle.read())
        handle.close()

    return list

# get the version of an application at the provided path
def get_version(path, is_lib = False):
    ver = ""
    string = ".version = \""

    if not is_lib:
        string = "_VERSION = \""

    f = open(path, "r")

    for line in f:
        pos = line.find(string)
        if pos >= 0:
            ver = line[(pos + len(string)):(len(line) - 2)]
            break

    f.close()

    return ver

# file manifest (reflects imgen.py)
manifest = {
    "common_versions" : {
        "bootloader" : get_version("./startup.lua"),
        "common" : get_version("./scada-common/util.lua", True),
        "comms" : get_version("./scada-common/comms.lua", True),
        "graphics" : get_version("./graphics/core.lua", True),
        "lockbox" : get_version("./lockbox/init.lua", True),
    },
    "app_versions" : {
        "reactor-plc" : get_version("./reactor-plc/startup.lua"),
        "rtu" : get_version("./rtu/startup.lua"),
        "supervisor" : get_version("./supervisor/startup.lua"),
        "coordinator" : get_version("./coordinator/startup.lua"),
        "pocket" : get_version("./pocket/startup.lua")
    },
    "files" : {
        # common files
        "system" : compress_files([ "initenv.lua", "startup.lua", "configure.lua", "LICENSE" ]),
        "scada-common" : compress_recursive(path_prefix + "./scada-common"),
        "graphics" : compress_recursive(path_prefix + "./graphics"),
        "lockbox" : compress_recursive(path_prefix + "./lockbox"),
        # platform files
        "reactor-plc" : compress_recursive(path_prefix + "./reactor-plc"),
        "rtu" : compress_recursive(path_prefix + "./rtu"),
        "supervisor" : compress_recursive(path_prefix + "./supervisor"),
        "coordinator" : compress_recursive(path_prefix + "./coordinator"),
        "pocket" : compress_recursive(path_prefix + "./pocket"),
    },
    "install_files" : {
        # common files
        "system" : [ "initenv.lua", "startup.lua", "configure.lua", "LICENSE" ],
        "scada-common" : list_files("./scada-common"),
        "graphics" : list_files("./graphics"),
        "lockbox" : list_files("./lockbox"),
        # platform files
        "reactor-plc" : list_files("./reactor-plc"),
        "rtu" : list_files("./rtu"),
        "supervisor" : list_files("./supervisor"),
        "coordinator" : list_files("./coordinator"),
        "pocket" : list_files("./pocket"),
    },
    "depends" : [ "system", "scada-common", "graphics", "lockbox" ]
}

PRETTY_SPACES = " " if PRETTY_EN else ""
PRETTY_NEWLINE = "\n" if PRETTY_EN else ""

# append data to a blob, returning its position as a Lua table
def add_data(blob, data):
    first = len(blob) + 1
    blob.extend(data)
    return f"{{{PRETTY_SPACES}{first},{PRETTY_SPACES}{len(blob)}{PRETTY_SPACES}}}"

# find a long comment level that the binary data can't unintentionally close early
def comment_eq(blob):
    k = 1
    while b"]" + b"=" * k + b"]" in blob + b"]":
        k += 1

    return b"=" * k

# write a script followed by its compressed data in a comment
def write_bundle(path, script, blob):
    eq = comment_eq(blob)

    f = open(path, "wb")
    f.write(script.encode('UTF-8') + b"\n--[" + eq + b"[" + blob + b"]" + eq + b"]")
    f.close()

    print(f"created bundle '{path}' ({os.path.getsize(path)} bytes)")

# write the application installation items as Lua tables
def write_items(body, items, indent, blob):
    indent_str = PRETTY_SPACES * indent
    for key, value in items.items():
        if isinstance(value, bytes):
            body = body + f"{indent_str}['{key}']{PRETTY_SPACES}={PRETTY_SPACES}{add_data(blob, value)},{PRETTY_NEWLINE}"
        else:
            body = body + f"{indent_str}['{key}']{PRETTY_SPACES}={PRETTY_SPACES}{{{PRETTY_NEWLINE}"
            body = write_items(body, value, indent + 4, blob)
            body = body + f"{indent_str}}},{PRETTY_NEWLINE}"

    return body

# create output directory
if not os.path.exists("./BUNDLE"):
    os.makedirs("./BUNDLE")

# get offline installer
ccmsim_file = open("./build/offline/ccmsim.lua", "r")
ccmsim_script = ccmsim_file.read()
ccmsim_file.close()

# get minified decompression library
deflate_file = open("./build/libdeflate/ccmsim-deflate.lua", "r")
deflate_lib = deflate_file.read()
deflate_file.close()

# application bundled files
for app in [ "reactor-plc", "rtu", "supervisor", "coordinator", "pocket" ]:
    app_file = app + "_" + build + ".lua"
    app_blob = bytearray()

    f_script = open("./build/offline/_offline.lua", "r")
    script = f_script.read()
    f_script.close()

    versions = manifest["common_versions"].copy()
    versions[app] = manifest["app_versions"][app]

    depends = manifest["depends"].copy()
    depends.append(app)

    # common files now included with app files
    body = f"local app_files = {{{PRETTY_NEWLINE}"

    for depend in depends:
        body = body + write_items("", { f"{depend}": manifest["files"][depend] }, 4, app_blob)

    body = body + "}\n"

    install_manifest = json.dumps({ "versions" : versions, "files" : manifest["install_files"], "depends" : depends })

    manifest_entry = add_data(app_blob, compress(install_manifest))
    ccmsim_entry = add_data(app_blob, compress(ccmsim_script))

    # include the closing bracket of the comment
    tail = len(comment_eq(app_blob)) + 2

    body = body + f"""local install_manifest, ccmsi_offline = {manifest_entry}, {ccmsim_entry}

-- read the compressed data from the binary comment at the end of this file
local handle = fs.open("install_{app_file}", "rb")
local app_data = handle.readAll():sub(-({len(app_blob)} + {tail}), -({tail} + 1))
handle.close()

-- delete the uploaded file to free up space
fs.delete("install_{app_file}")

local LibDeflate = (function()
{deflate_lib}
end)()

{script}"""

    write_bundle("./BUNDLE/install_" + app_file, body, app_blob)
