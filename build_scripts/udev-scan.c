// For libudev-zero: finds the devices without a file in /dev, too, such as sound cards. Those
// that have one were found in /sys/dev already.
static void scan_directories(struct udev_enumerate *udev_enumerate, const char *path, const char *inner)
{
    int i, j, cnt, inner_cnt;
    struct dirent **de, **inner_de;
    char name[PATH_MAX];

    cnt = scandir(path, &de, filter_dot, NULL);

    for (i = 0; i < cnt; i++) {
        snprintf(name, sizeof(name), "%s/%s%s", path, de[i]->d_name, inner);
        inner_cnt = scandir(name, &inner_de, filter_dot, NULL);

        for (j = 0; j < inner_cnt; j++) {
            snprintf(name, sizeof(name), "%s/%s%s/%s/dev", path, de[i]->d_name, inner, inner_de[j]->d_name);

            if (access(name, F_OK) != 0) {
                name[strlen(name) - strlen("/dev")] = '\0';
                add_device(udev_enumerate, name);
            }

            free(inner_de[j]);
        }

        if (inner_cnt >= 0) {
            free(inner_de);
        }

        free(de[i]);
    }

    if (cnt >= 0) {
        free(de);
    }
}

