/*
** vedis_helper.c - test helper: what the methods of Vedis do not show
**
** The tests in vedis.rb use the module VedisHelper for the error log of a
** store, for the records of vedis itself, and for the bytes of a file.
*/

#include <mruby.h>
#include <mruby/data.h>
#include <mruby/string.h>
#include <errno.h>
#include <fcntl.h>
#include <string.h>
#include <sys/stat.h>
#include <unistd.h>
#include "../src/vedis.h"

/* The number of bytes in the error log of the store */
static mrb_value vedis_helper_log_size(mrb_state *mrb, mrb_value self)
{
    mrb_value store;
    const char *err;
    int len = 0;

    mrb_get_args(mrb, "o", &store);
    vedis_config((vedis *)DATA_PTR(store), VEDIS_CONFIG_ERR_LOG, &err, &len);
    return mrb_fixnum_value(len);
}

/* Removes a record that the methods of Vedis do not reach */
static mrb_value vedis_helper_delete(mrb_state *mrb, mrb_value self)
{
    mrb_value store;
    char *key;
    mrb_int len;

    mrb_get_args(mrb, "os", &store, &key, &len);
    return mrb_bool_value(vedis_kv_delete((vedis *)DATA_PTR(store), key, len) == VEDIS_OK);
}

/* The bytes of an Integer, from the highest one on */
static mrb_value vedis_helper_bytes(mrb_state *mrb, mrb_value self)
{
    mrb_int n, size, i;
    char bytes[8];

    mrb_get_args(mrb, "ii", &n, &size);
    for (i = 0; i < size && i < 8; i++) {
        bytes[i] = (char)((uint64_t)n >> 8 * (size - 1 - i));
    }
    return mrb_str_new(mrb, bytes, i);
}

static mrb_value vedis_helper_unlink(mrb_state *mrb, mrb_value self)
{
    char *path;

    mrb_get_args(mrb, "z", &path);
    return mrb_bool_value(unlink(path) == 0);
}

static void vedis_helper_check(mrb_state *mrb, int ok)
{
    if (!ok) {
        mrb_raise(mrb, E_RUNTIME_ERROR, strerror(errno));
    }
}

/* The bytes of a file */
static mrb_value vedis_helper_read(mrb_state *mrb, mrb_value self)
{
    char *path;
    struct stat st;
    mrb_value data;
    int fd;

    mrb_get_args(mrb, "z", &path);
    fd = open(path, O_RDONLY);
    vedis_helper_check(mrb, fd != -1 && fstat(fd, &st) == 0);
    data = mrb_str_new(mrb, NULL, st.st_size);
    vedis_helper_check(mrb, read(fd, RSTRING_PTR(data), st.st_size) == st.st_size);
    close(fd);
    return data;
}

/* Makes a file with these bytes */
static mrb_value vedis_helper_write(mrb_state *mrb, mrb_value self)
{
    char *path, *data;
    mrb_int len;
    int fd;

    mrb_get_args(mrb, "zs", &path, &data, &len);
    fd = open(path, O_WRONLY | O_CREAT | O_TRUNC, 0600);
    vedis_helper_check(mrb, fd != -1 && write(fd, data, len) == len);
    close(fd);
    return mrb_nil_value();
}

/* The number of files that this process has open */
static mrb_value vedis_helper_open_files(mrb_state *mrb, mrb_value self)
{
    int fd, n = 0;

    for (fd = 0; fd < 1024; fd++) {
        n += fcntl(fd, F_GETFD) != -1;
    }
    return mrb_fixnum_value(n);
}

void mrb_mruby_vedis_gem_test(mrb_state *mrb)
{
    struct RClass *m = mrb_define_module(mrb, "VedisHelper");

    mrb_define_module_function(mrb, m, "log_size", vedis_helper_log_size, MRB_ARGS_REQ(1));
    mrb_define_module_function(mrb, m, "delete", vedis_helper_delete, MRB_ARGS_REQ(2));
    mrb_define_module_function(mrb, m, "bytes", vedis_helper_bytes, MRB_ARGS_REQ(2));
    mrb_define_module_function(mrb, m, "unlink", vedis_helper_unlink, MRB_ARGS_REQ(1));
    mrb_define_module_function(mrb, m, "read", vedis_helper_read, MRB_ARGS_REQ(1));
    mrb_define_module_function(mrb, m, "write", vedis_helper_write, MRB_ARGS_REQ(2));
    mrb_define_module_function(mrb, m, "open_files", vedis_helper_open_files, MRB_ARGS_NONE());
}
