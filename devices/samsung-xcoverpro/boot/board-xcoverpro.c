// SPDX-License-Identifier: GPL-2.0
/*
 * Samsung Galaxy XCover Pro (SM-G715FN, Exynos 9611)
 *
 * The framebuffer address comes from the "fb_handover" node of the stock
 * device tree overlay, the size from its nt36672a panel node (0x438 x 0x924).
 */

#include <board.h>
#include <util.h>
#include <drivers/framework.h>
#include <lib/simplefb.h>

static struct video_info xcoverpro_fb = {
	.format = FB_FORMAT_ARGB8888,
	.width = 1080,
	.height = 2340,
	.stride = 4,
	.address = (void *)0xca000000
};

static const struct device xcoverpro_devices[] = {
	{ "simplefb", &xcoverpro_fb, "fb" },
};

struct board_data board_ops = {
	.name = "samsung-xcoverpro",
	.devices = xcoverpro_devices,
	.num_devices = ARRAY_SIZE(xcoverpro_devices),
	.quirks = 0
};
