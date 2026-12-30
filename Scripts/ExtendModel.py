"""Expose three COCO scores already present in the RoadLens 1.4 graph."""
from coremltools.proto import Model_pb2
import hashlib,sys,copy
from pathlib import Path
raw = Path(sys.argv[1]).read_bytes()
assert hashlib.sha256(raw).hexdigest() == '7dce04a17519e8f5566a20f086fed81b7118246d835ecca9328da20a592f42f8'
model = Model_pb2.Model()
model.ParseFromString(raw)
layers = model.neuralNetwork.layers
join = copy.deepcopy(layers[-1])
del layers[-1]
slice_template, multiply_template = copy.deepcopy(layers[-2]), copy.deepcopy(layers[-1])
for label, idx in [('person',0), ('bicycle',1), ('motorcycle',3)]:
    cut = layers.add()
    cut.CopyFrom(slice_template)
    cut.name = cut.output[0] = label+'_class'
    cut.slice.startIndex, cut.slice.endIndex = 5+idx, 6+idx
    score = layers.add()
    score.CopyFrom(multiply_template)
    score.name = score.output[0] = label+'_score'
    score.input[1] = cut.name
    join.input.append(score.name)
layers.append(join)
model.description.output[0].type.multiArrayType.shape[:] = [1,4620,11]
model.description.metadata.shortDescription = 'YOLOX Tiny COCO subset for RoadLens. BGR 640x352. Raw boxes and seven confidence scores.'
Path(sys.argv[2]).write_bytes(model.SerializeToString())
