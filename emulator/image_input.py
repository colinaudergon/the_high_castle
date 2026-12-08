import numpy as np
import matplotlib.pyplot as plt
from PIL import Image


def image_to_grey_scale_array(image_path):
    with Image.open(image_path) as image:
        gray_array = np.array(image.convert("L"))
    return gray_array

def get_image_dimension(image_path):
    with Image.open(image_path) as image:
        width, height = image.size  # height = number of lines
    return width, height 

def show_image(image_array,is_grey_scale):
    if(is_grey_scale):
        plt.imshow(image_array, cmap="gray", vmin=0, vmax=255)
    else:
        plt.imshow(image_array)

    plt.axis("off")
    plt.show()

# show_image(image_to_grey_scale_array("test_image/test_img.jpg"),True)



