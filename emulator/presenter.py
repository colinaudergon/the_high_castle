import tkinter as tk
from pathlib import Path
from tkinter import filedialog

import numpy as np
import matplotlib.pyplot as plt
from matplotlib.widgets import Button, Slider

from image_input import image_to_grey_scale_array
from processor import (
    SAMPLE_COUNT,
    COMP_CHANNEL_COUNT,
    ENABLE_SOURCE_COUNT,
    ENABLE_MODIFIER_NEUTRAL,
    OPERATION_COUNT,
    compute_thresholds,
    compute_output_bus,
    convert_signal_to_rgb_image,
)


def show_image(image_array, is_grey_scale):
    if is_grey_scale:
        plt.imshow(image_array, cmap="gray", vmin=0, vmax=255)
    else:
        plt.imshow(image_array)

    plt.axis("off")
    plt.show()


def plot_comparison(ax, signal, vth_pos, vth_neg, output_bus, title):
    ax.plot(signal, color="black", linewidth=2, label="signal")
    ax.plot(vth_pos, color="red", linestyle="--", label="vth_pos")
    ax.plot(vth_neg, color="blue", linestyle="--", label="vth_neg")
    for channel_index in range(COMP_CHANNEL_COUNT):
        ax.step(range(SAMPLE_COUNT),
                output_bus[channel_index] - 1.5 * (channel_index + 1),
                where="post", color=f"C{channel_index}", label=f"out {channel_index}")
    ax.set_title(title)
    ax.legend(fontsize=6, ncol=2)
    return ax


def compute_and_plot(ax, center_value, span_min, span_max, signal):
    vth_pos, vth_neg = compute_thresholds(center_value, span_min, span_max)
    output_bus = compute_output_bus(signal, vth_pos, vth_neg)
    plot_comparison(ax, signal, vth_pos, vth_neg, output_bus,
                    f"Center {center_value}, span {span_min} to {span_max}")
    return output_bus


def choose_image_file():
    root = tk.Tk()
    root.withdraw()
    root.attributes("-topmost", True)
    image_path = filedialog.askopenfilename(
        title="Load image",
        filetypes=[("Images", "*.png *.jpg *.jpeg *.bmp *.tif *.tiff"), ("All files", "*.*")])
    root.destroy()
    return image_path


def show_image_with_threshold_sliders(initial_center=0.5, initial_span=0.0):
    current_image = {"signal": None, "shape": None}  # nothing loaded until the button is used
    placeholder_delay_max = 1  # replaced by the image width on load

    fig, ax = plt.subplots(figsize=(8, 8))
    fig.subplots_adjust(bottom=0.42)
    image_artist = ax.imshow(np.zeros((1, 1, 3), dtype=np.uint8))
    ax.set_title("No image loaded")
    ax.axis("off")

    load_button = Button(fig.add_axes([0.02, 0.94, 0.15, 0.04]), "Load image")

    center_slider = Slider(fig.add_axes([0.15, 0.33, 0.7, 0.025]), "Center",
                           0.0, 1.0, valinit=initial_center)
    span_slider = Slider(fig.add_axes([0.15, 0.29, 0.7, 0.025]), "Span",
                         -1.0, 1.0, valinit=initial_span)
    enable_slider = Slider(fig.add_axes([0.15, 0.25, 0.7, 0.025]), "Enable",
                           0, ENABLE_SOURCE_COUNT - 1, valinit=0, valstep=1, valfmt="%d")
    enable_modifier_slider = Slider(fig.add_axes([0.15, 0.21, 0.7, 0.025]), "Enable mod",
                                    0.0, 1.0, valinit=ENABLE_MODIFIER_NEUTRAL)
    # one delay slider per bit, 0 to image width
    delay_sliders = [
        Slider(fig.add_axes([0.15, 0.17 - 0.04 * bit_index, 0.7, 0.025]), f"Delay bit {bit_index}",
               0, placeholder_delay_max, valinit=0, valstep=1, valfmt="%d")
        for bit_index in range(3)
    ]
    operation_slider = Slider(fig.add_axes([0.15, 0.05, 0.7, 0.025]), "Operation",
                              0, OPERATION_COUNT - 1, valinit=0, valstep=1, valfmt="%d")

    def update_image(_):
        if current_image["signal"] is None:
            return
        image_height, image_width = current_image["shape"]
        image_artist.set_data(convert_signal_to_rgb_image(
            current_image["signal"], current_image["shape"],
            center_slider.val, span_slider.val,
            int(enable_slider.val), enable_modifier_slider.val, int(operation_slider.val),
            tuple(int(delay_slider.val) for delay_slider in delay_sliders)))
        image_artist.set_extent((-0.5, image_width - 0.5, image_height - 0.5, -0.5))
        ax.set_xlim(-0.5, image_width - 0.5)
        ax.set_ylim(image_height - 0.5, -0.5)
        fig.canvas.draw_idle()

    def load_new_image(_):
        image_path = choose_image_file()
        if not image_path:  # dialog cancelled
            return
        gray_array = image_to_grey_scale_array(image_path)
        current_image["signal"] = (gray_array.astype(float) / 255.0).ravel()
        current_image["shape"] = gray_array.shape
        new_image_width = gray_array.shape[1]
        for delay_slider in delay_sliders:
            # delay range follows the new image width, and set_val triggers the redraw
            delay_slider.valmax = new_image_width
            delay_slider.ax.set_xlim(delay_slider.valmin, new_image_width)
            delay_slider.set_val(min(delay_slider.val, new_image_width))
        ax.set_title(Path(image_path).name)
        update_image(None)

    load_button.on_clicked(load_new_image)
    center_slider.on_changed(update_image)
    span_slider.on_changed(update_image)
    enable_slider.on_changed(update_image)
    enable_modifier_slider.on_changed(update_image)
    for delay_slider in delay_sliders:
        delay_slider.on_changed(update_image)
    operation_slider.on_changed(update_image)
    plt.show()
