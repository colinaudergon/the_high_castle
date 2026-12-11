import numpy as np
from PIL import Image


def image_to_grey_scale_array(image_path):
    with Image.open(image_path) as image:
        gray_array = np.array(image.convert("L"))
    return gray_array

def get_image_dimension(image_path):
    with Image.open(image_path) as image:
        width, height = image.size  # height = number of lines
    return width, height
