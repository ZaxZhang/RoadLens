"""Convert the official YOLOX Tiny 0.1.1rc0 weights with YOLOX 0.3.0 for RoadLens.
Run next to the extracted YOLOX-0.3.0 directory and model.pth. No training utilities needed."""
from pathlib import Path
import sys, types, logging
import torch
import numpy as np
import coremltools as ct
from PIL import Image
torch.set_num_threads(2)
sys.path.insert(0, str(Path('YOLOX-0.3.0').absolute()))
# The upstream training helper imports CUDA and OpenCV. These symbols are unused for raw inference.
sys.modules['loguru'] = types.SimpleNamespace(logger=logging)
sys.modules['yolox.utils'] = types.SimpleNamespace(bboxes_iou=None, meshgrid=None)
from yolox.models import YOLOPAFPN, YOLOXHead, YOLOX
class Road(torch.nn.Module):
    def __init__(self):
        super().__init__()
        self.net=YOLOX(YOLOPAFPN(0.33,0.375),YOLOXHead(80,0.375))
        self.net.load_state_dict(torch.load("model.pth",map_location="cpu",weights_only=True)["model"])
        for m in self.net.modules():
            if isinstance(m, torch.nn.BatchNorm2d):
                m.eps=1e-3
                m.momentum=0.03
        self.net.head.decode_in_inference=False
    def forward(self, x):
        z=self.net(x)
        # Four raw box channels followed by car, bus, truck, traffic light, person, bicycle, motorcycle.
        return torch.cat([z[:,:,:4]] + [z[:,:,4:5]*z[:,:,i+5:i+6] for i in (2,5,7,9,0,1,3)],dim=2)
net=Road().eval()
img = Image.open('YOLOX-0.3.0/assets/dog.jpg').convert('RGB').resize((640,352))
x=torch.from_numpy(np.asarray(img)[:,:,::-1].transpose(2,0,1).copy()).float()[None]
with torch.no_grad():
    out=net(x)[0]
    print(out.shape, out[:,4:].amax(dim=0))
    print([(i.item(),out[i].tolist()) for i in torch.where(out[:,4:].amax(dim=1)>.25)[0][:10]])
    trace=torch.jit.trace(net, x)
model=ct.convert(trace, inputs=[ct.ImageType(name="image",shape=x.shape,color_layout=ct.colorlayout.BGR)],
    outputs=[ct.TensorType(name='predictions')], convert_to="neuralnetwork",minimum_deployment_target=ct.target.iOS14)
from coremltools.models.neural_network.quantization_utils import quantize_weights
model=quantize_weights(model,nbits=16)
model.author="Megvii Inc. (YOLOX), RoadLens conversion"
model.license="Apache License 2.0"
model.short_description="YOLOX Tiny COCO subset for RoadLens. BGR 640x352. Raw boxes and seven confidence scores."
print(model.get_spec().description)
model.save("RoadObjects.mlmodel")
