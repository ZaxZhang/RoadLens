"""Offline weight/shape sanity check, independent of Apple's Core ML runtime.

Run in the conversion work directory as described in README. Evaluates this
particular graph's operations on CPU and checks the public YOLOX sample.
"""
import sys
import numpy as np
import torch as t
import torch.nn.functional as f
from PIL import Image
from coremltools.models.utils import load_spec

def weights(w):
    return t.from_numpy(np.frombuffer(w.float16Value,dtype='<f2').astype('float32'))

def evaluate(layer, inputs):
    name = layer.WhichOneof('layer')
    op = getattr(layer,name)
    x = inputs[0]
    if name == 'convolution':
        w = weights(op.weights).reshape(op.outputChannels,op.kernelChannels,*op.kernelSize)
        b = weights(op.bias) if op.hasBias else None
        return f.conv2d(x,w,b,tuple(op.stride),tuple(n.startEdgeSize for n in op.valid.paddingAmounts.borderAmounts))
    if name == 'activation':
        assert op.HasField('sigmoid')
        return x.sigmoid()
    if name == 'slice':
        dims = [slice(None)] * x.dim()
        dims[{0:-3,1:-2,2:-1}[op.axis]] = slice(op.startIndex,op.endIndex,op.stride)
        return x[tuple(dims)]
    if name == 'pooling':
        return f.max_pool2d(x,tuple(op.kernelSize),tuple(op.stride),tuple(n.startEdgeSize for n in op.valid.paddingAmounts.borderAmounts))
    if name == 'concat': return t.cat(inputs,dim=-3)
    if name == 'concatND': return t.cat(inputs,dim=op.axis)
    if name == 'add': return x+inputs[1]
    if name == 'multiply': return x*inputs[1]
    if name == 'upsample': return f.interpolate(x,scale_factor=tuple(op.scalingFactor),mode='nearest')
    if name == 'reshapeStatic': return x.reshape(*op.targetShape)
    if name == 'transpose': return x.permute(*op.axes)
    raise ValueError(name)

t.set_num_threads(2)
spec = load_spec(sys.argv[1])
image = Image.open('YOLOX-0.3.0/assets/dog.jpg').convert('RGB').resize((640,352))
assert spec.description.input[0].type.imageType.colorSpace == 30
tensors = {'image':t.from_numpy(np.asarray(image)[:,:,::-1].transpose(2,0,1).copy()).float()[None]}
for layer in spec.neuralNetwork.layers:
    tensors[layer.output[0]] = evaluate(layer, [tensors[i] for i in layer.input])
z = tensors['predictions']
print('shape', z.shape)
assert list(z.shape)==[1,4620,11] and t.isfinite(z).all()
i=z[0,:,4].argmax().item()
print('Peak car prediction',i,z[0,i])
assert i in (3709,3750) and abs(float(z[0,i,4])-0.8533) < 0.02
