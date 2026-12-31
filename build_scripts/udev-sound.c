// For libudev-zero: what udevd says about sound cards. PipeWire only uses those with
// SOUND_INITIALIZED, and names them after ID_PATH.
static void set_properties_of_sound(struct udev_device *udev_device)
{
    const char *subsystem = udev_device_get_subsystem(udev_device);
    const char *name = udev_device_get_sysname(udev_device);
    struct udev_device *parent;
    char path[NAME_MAX];

    if (!subsystem || !name || strcmp(subsystem, "sound") != 0 || strncmp(name, "card", 4) != 0) {
        return;
    }

    udev_list_entry_add(&udev_device->properties, "SOUND_INITIALIZED", "1", 0);

    for (parent = udev_device_get_parent(udev_device); parent; parent = udev_device_get_parent(parent)) {
        subsystem = udev_device_get_subsystem(parent);
        name = udev_device_get_sysname(parent);

        if (!subsystem || !name || (strcmp(subsystem, "pci") != 0 && strcmp(subsystem, "usb") != 0)) {
            continue;
        }

        snprintf(path, sizeof(path), "%s-%s", subsystem, name);
        udev_list_entry_add(&udev_device->properties, "ID_PATH", path, 0);
        udev_list_entry_add(&udev_device->properties, "ID_BUS", subsystem, 0);
        return;
    }
}

