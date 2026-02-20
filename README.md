# MS912x / MS9133 Linux DRM Reverse Engineering (PoC)

This repository contains a Proof of Concept (PoC) Linux DRM (Direct Rendering Manager) driver for the proprietary MacroSilicon MS912x / MS9133 USB-to-HDMI display adapters.

Currently, there is no official Linux support for these specific newer variants. Through USB packet sniffing and driver injection, we successfully bypassed the hardware locks and forced the chip to initialize as a display adapter on Linux Kernel 6.18.

**⚠️ WARNING:** This is an experimental PoC. Loading the current code on a multi-GPU system or modern compositor (like Pop!_OS Cosmic) will likely result in a Kernel Panic or input freeze due to missing DMA-BUF handlers and VBLANK timers.

## 🎯 What We Achieved (The Breakthroughs)

During our reverse-engineering sessions, we uncovered exactly how MacroSilicon bypassed standard display initialization protocols.

### 1. The HID `SET_REPORT` Disguise
The MS9133 chip does not use standard USB Video Class (UVC) or standard vendor-specific control transfers to wake up the HDMI port. Instead, they disguised the display initialization sequence as a fake Keyboard/Mouse payload using a **USB HID `SET_REPORT`** request to sneak past OS security checks.

### 2. The "Magic Key" Payload
We extracted the exact hardware handshake required to wake the chip from "No Signal" sleep mode. Injecting this 8-byte payload successfully causes the adapter to announce itself as a display to the Linux DRM subsystem.

**The USB Control Transfer parameters:**
* **bmRequestType:** `0x21` (Class, Interface, Host-to-Device)
* **bRequest:** `0x09` (SET_REPORT)
* **wValue:** `0x0300`
* **wIndex:** `0x0000`
* **wLength:** `8`
* **The Magic Payload:** `b5 00 32 00 00 00 00 00`

```c
// Example Kernel Implementation of the Wake-Up Sequence
u8 magic[] = {0xb5, 0x00, 0x32, 0x00, 0x00, 0x00, 0x00, 0x00};
usb_control_msg(udev, usb_sndctrlpipe(udev, 0),
                0x09, 0x21, 0x0300, 0x0000,
                magic, 8, 1000);
```

### 3. Basic DRM Skeleton

We established a working DKMS pipeline for Kernel 6.18 that successfully registers card2 in /dev/dri/, allowing desktop environments to "see" the monitor.

## 🚧 Where We Stopped (The Roadblocks)

The hardware is unlocked, but the Linux memory management is incomplete. We stopped development here to hand off the hardware keys to experienced kernel developers. To make this driver usable, the following subsystems need to be written:

### 1. Software VBLANK Emulation (The Interrupt Storm)

**The Problem:** The driver currently lacks a high-resolution software timer (hrtimer) to simulate vertical blanking (VBLANK).
**The Result:** Modern compositors instantly flood the CPU with thousands of frames per second, creating an interrupt storm that chokes the USB controller and freezes physical mice.

### 2. DMA-BUF / PRIME Memory Sharing

**The Problem:** The current skeleton uses standard drm_gem_vmap to read framebuffer pixels. On systems with a discrete GPU (Nvidia/Intel), the compositor renders the desktop in high-speed GPU memory.
**The Result:** When our driver attempts to pull those pixels over to the USB bus, it triggers a memory-access segmentation fault and a hard Kernel Panic. A proper prime_import_sg_table pipeline must be written to safely share memory across the PCIe/USB boundary.

### 3. Asynchronous URB Submission

**The Problem:** Framebuffer pixels are currently pushed using usb_bulk_msg(), which blocks the thread until completion.
**The Result:** Sending 1920x1080 frames synchronously causes severe UI stuttering. This needs to be rewritten using usb_alloc_urb() and usb_submit_urb() with proper completion handler callbacks.

## 🛠️ Hardware Tested

* **Device:** MacroSilicon USB-to-HDMI Adapter
* **USB ID:** 0x345f:0x9133
* **OS:** Pop!_OS (Cosmic Desktop)
* **Kernel:** 6.18.7-generic

## 🤝 Calling Kernel Developers

The hardest part—extracting the undocumented hardware initialization sequence—is done. If you know how to write DMA-BUF prime importers and software VBLANK timers for the DRM subsystem, the keys to the castle are above. Have at it!
