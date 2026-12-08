# center and span interaction calcultation
# LZX standard is 0-1v
# Internal standard is 0-5v for cv
# Vth_pos = center + span/2
# Vth_neg = center - span/2
# Visualize the impact of modulating thresholds

import numpy as np
from functools import lru_cache
import matplotlib.pyplot as plt
from matplotlib.widgets import Slider
from image_input import image_to_grey_scale_array,get_image_dimension,show_image

SAMPLE_COUNT = 100
COMP_CHANNEL_COUNT = 9  # taps 0 and 8 are the window bounds, taps 1 to 7 slice it into 8 bands


def compute_thresholds(center_value, span_min, span_max, sample_count=SAMPLE_COUNT):
    center = np.full(sample_count, center_value)
    span = np.linspace(span_min, span_max, sample_count)
    return center + span / 2, center - span / 2

def compute_output_bus(signal, vth_pos, vth_neg):
    output_bus = np.zeros((COMP_CHANNEL_COUNT, len(signal)))
    is_inverted = (vth_pos - vth_neg) < 0  # span == 0 keeps normal polarity (hard comparator)
    for channel_index in range(COMP_CHANNEL_COUNT):
        tap = vth_neg + (vth_pos - vth_neg) * channel_index / (COMP_CHANNEL_COUNT - 1)
        output_bus[channel_index] = np.where(is_inverted, signal < tap, signal > tap)
    return output_bus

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

def generate_sinusoid_signal(signal_amplitude,dc_offset,period_count=1):
    return  dc_offset + signal_amplitude * np.sin(
        np.linspace(0, 2 * np.pi * period_count, SAMPLE_COUNT))

def compute_and_plot(ax, center_value, span_min, span_max, signal):
    vth_pos, vth_neg = compute_thresholds(center_value, span_min, span_max)
    output_bus = compute_output_bus(signal, vth_pos, vth_neg)
    plot_comparison(ax, signal, vth_pos, vth_neg, output_bus,
                    f"Center {center_value}, span {span_min} to {span_max}")
    return output_bus


def priority_encode(input_bus):
    channel_count, sample_count = input_bus.shape
    is_active = input_bus > 0
    any_input_active = is_active.any(axis=0)  # "valid" flag

    # 1-based index of the highest active input, 0 if none: n inputs give 0 to n
    highest_active_index = channel_count - 1 - np.argmax(is_active[::-1], axis=0)
    encoded_value = np.where(any_input_active, highest_active_index + 1, 0)
    return encoded_value, any_input_active

def encoded_value_to_bits(encoded_value, bit_count=3):
    # shape (bit_count, sample_count), row 0 = LSB
    return (encoded_value[None, :] >> np.arange(bit_count)[:, None]) & 1

def apply_enable(encoded_value, enable_signal):
    return np.where(enable_signal, encoded_value, 0)


def bits_to_rgb_image(bits, image_shape):
    # bit 0 -> red, bit 1 -> green, bit 2 -> blue
    rgb_image = np.zeros((*image_shape, 3), dtype=np.uint8)
    for color_channel_index in range(3):
        rgb_image[..., color_channel_index] = (
            bits[color_channel_index].reshape(image_shape) * 255)
    return rgb_image

@lru_cache(maxsize=None)
def load_enable_mask(mask_path):
    return image_to_grey_scale_array(mask_path)


ENABLE_SOURCE_COUNT = 5
ENABLE_MODIFIER_NEUTRAL = 0.5  # keeps each source at its original shape


def get_enable_signal(selector, enable_modifier, normalized_image, vth_pos, vth_neg):
    # enable_modifier is 0.0 to 1.0, its meaning depends on the selected source
    image_shape = normalized_image.shape
    if selector == 0:  # always enabled, modifier unused
        return np.ones(image_shape, dtype=bool)
    if selector == 1:  # left part only, modifier = fraction of the width
        enable_signal = np.zeros(image_shape, dtype=bool)
        enable_signal[:, : int(image_shape[1] * enable_modifier)] = True
        return enable_signal
    if selector == 2:  # checkerboard, modifier = square size (0 to 100 pixels)
        square_size = max(1, round(enable_modifier * 100))
        rows, cols = np.indices(image_shape)
        return ((rows // square_size + cols // square_size) % 2) == 0
    if selector == 3:  # second image, modifier = brightness level that enables
        enable_mask = load_enable_mask("enable_mask.png")
        if enable_mask.shape != image_shape:
            raise ValueError(
                f"enable_mask.png shape {enable_mask.shape} != image shape {image_shape}")
        return enable_mask > enable_modifier * 255
    if selector == 4:  # window key, modifier scales the window width (0.5 = unchanged)
        lower_threshold = min(vth_neg[0], vth_pos[0])
        upper_threshold = max(vth_neg[0], vth_pos[0])
        window_center = (lower_threshold + upper_threshold) / 2
        window_half_width = (upper_threshold - lower_threshold) / 2 * (enable_modifier * 2)
        return np.abs(normalized_image - window_center) < window_half_width
    raise ValueError(f"Unknown enable selector: {selector}")


def delay_stream(pixel_stream, delay_samples, fill_value=0):
    delayed_stream = np.full_like(pixel_stream, fill_value)
    if delay_samples < len(pixel_stream):
        delayed_stream[delay_samples:] = pixel_stream[: len(pixel_stream) - delay_samples]
    return delayed_stream


def delay_each_bit(encoded_value, bit_delay_samples):
    # one independent delay line per bit, bit_delay_samples[0] is the LSB
    delayed_bits = [
        delay_stream((encoded_value >> bit_index) & 1, delay_samples)
        for bit_index, delay_samples in enumerate(bit_delay_samples)
    ]
    return re_encode_value(delayed_bits[2], delayed_bits[1], delayed_bits[0])


OPERATION_COUNT = 8


def re_encode_value(bit_2,bit_1,bit_0):
    # & 1 keeps only the lowest bit, so ~ (which gives -1 or -2 on 0/1 ints) stays valid
    return ((bit_2 & 1) << 2) | ((bit_1 & 1) << 1) | (bit_0 & 1)

def process_encoded_signal(encoded_value, operation):

    bit_0 = (encoded_value >> 0) & 1   # LSB
    bit_1 = (encoded_value >> 1) & 1
    bit_2 = (encoded_value >> 2) & 1   # MSB

    if operation == 0:

        return re_encode_value(bit_2,bit_1,bit_0) # Bypass
    if operation == 1:
        return re_encode_value((bit_2 & bit_1),(bit_1 & bit_0),(bit_0 & bit_2)) # and
    if operation == 2:
        return re_encode_value(~(bit_2 & bit_1),~(bit_1 & bit_0),~(bit_0 & bit_2)) # nand
    if operation == 3:
        return re_encode_value((bit_2 | bit_1),(bit_1 | bit_0),(bit_0 | bit_2)) # or
    if operation == 4:
        return re_encode_value(~(bit_2 | bit_1),~(bit_1 | bit_0),~(bit_0 | bit_2)) # nor
    if operation == 5:
        return re_encode_value((bit_2 ^ bit_1),(bit_1 ^ bit_0),(bit_0 ^ bit_2)) # xor
    if operation == 6:
        return re_encode_value(~(bit_2 ^ bit_1),~(bit_1 ^ bit_0),~(bit_0 ^ bit_2)) # xnor
    if operation == 7:
        return re_encode_value(bit_2,bit_1,bit_0)
    raise ValueError(f"Unknown operation: {operation}")








def convert_signal_to_rgb_image(signal, image_shape, center_value, span_value,
                                enable_selector=0, enable_modifier=ENABLE_MODIFIER_NEUTRAL,
                                operation=0, bit_delay_samples=(0, 0, 0)):
    # single-sample thresholds broadcast over all pixels
    vth_pos, vth_neg = compute_thresholds(center_value, span_value, span_value, sample_count=1)
    output_bus = compute_output_bus(signal, vth_pos, vth_neg)


    encoded_value, _ = priority_encode(output_bus[1:-1])  # inner taps 1 to 7 only
    encoded_value = delay_each_bit(encoded_value, bit_delay_samples)
    encoded_value = process_encoded_signal(encoded_value, operation)
    enable_signal = get_enable_signal(
        enable_selector, enable_modifier, signal.reshape(image_shape), vth_pos, vth_neg)
    encoded_value = apply_enable(encoded_value, enable_signal.ravel())
    encoded_bits = encoded_value_to_bits(encoded_value)  # 3 bits per pixel
    return bits_to_rgb_image(encoded_bits, image_shape)


def show_image_with_threshold_sliders(signal, image_shape, initial_center=0.5, initial_span=0.0):
    fig, ax = plt.subplots(figsize=(8, 8))
    fig.subplots_adjust(bottom=0.42)
    image_artist = ax.imshow(
        convert_signal_to_rgb_image(signal, image_shape, initial_center, initial_span))
    ax.axis("off")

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
               0, image_shape[1], valinit=0, valstep=1, valfmt="%d")
        for bit_index in range(3)
    ]
    operation_slider = Slider(fig.add_axes([0.15, 0.05, 0.7, 0.025]), "Operation",
                              0, OPERATION_COUNT - 1, valinit=0, valstep=1, valfmt="%d")

    def update_image(_):
        image_artist.set_data(convert_signal_to_rgb_image(
            signal, image_shape, center_slider.val, span_slider.val,
            int(enable_slider.val), enable_modifier_slider.val, int(operation_slider.val),
            tuple(int(delay_slider.val) for delay_slider in delay_sliders)))
        fig.canvas.draw_idle()

    center_slider.on_changed(update_image)
    span_slider.on_changed(update_image)
    enable_slider.on_changed(update_image)
    enable_modifier_slider.on_changed(update_image)
    for delay_slider in delay_sliders:
        delay_slider.on_changed(update_image)
    operation_slider.on_changed(update_image)
    plt.show()

gray_array = image_to_grey_scale_array("test_image/test_img.jpg")
normalized_signal = gray_array.astype(float) / 255.0  # 0.0 to 1.0

signal = normalized_signal.ravel()

show_image_with_threshold_sliders(signal, gray_array.shape)
