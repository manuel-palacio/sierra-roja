#!/usr/bin/env python3
"""Puts an animation clip from one glTF file into another that has the same skeleton.

    uv run --with pygltflib python3 tools/add_clip.py assets/characters/soldier/soldier.glb crawl.glb Crawl_Fwd_Loop

The clip's channels are matched to the model's bones by name, and its key times and values are
copied in as they are, so the model's mesh, skeleton and other clips are not touched. A clip of
the same name already in the model is replaced. tools/blender/crawl.py makes the crawl this way.
"""
import sys

from pygltflib import GLTF2, Accessor, Animation, AnimationChannel, AnimationChannelTarget, AnimationSampler, BufferView

COMPONENTS = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4}
BYTES = {5120: 1, 5121: 1, 5122: 2, 5123: 2, 5125: 4, 5126: 4}


def add_clip(model_path: str, clip_path: str, name: str) -> int:
    model, source = GLTF2().load(model_path), GLTF2().load(clip_path)
    clip = next(a for a in source.animations if a.name == name)
    blob, source_blob = bytearray(model.binary_blob()), source.binary_blob()
    node_of = {node.name: i for i, node in enumerate(model.nodes)}
    copied = {}

    def copy(index: int) -> int:
        if index in copied:
            return copied[index]
        accessor = source.accessors[index]
        view = source.bufferViews[accessor.bufferView]
        start = (view.byteOffset or 0) + (accessor.byteOffset or 0)
        length = accessor.count * COMPONENTS[accessor.type] * BYTES[accessor.componentType]
        while len(blob) % 4:
            blob.append(0)
        model.bufferViews.append(BufferView(buffer=0, byteOffset=len(blob), byteLength=length))
        blob.extend(source_blob[start:start + length])
        model.accessors.append(Accessor(bufferView=len(model.bufferViews) - 1, byteOffset=0,
                componentType=accessor.componentType, count=accessor.count, type=accessor.type,
                min=accessor.min, max=accessor.max))
        copied[index] = len(model.accessors) - 1
        return copied[index]

    added = Animation(name=name, samplers=[], channels=[])
    for channel in clip.channels:
        bone = source.nodes[channel.target.node].name
        if bone not in node_of:
            continue
        sampler = clip.samplers[channel.sampler]
        added.samplers.append(AnimationSampler(input=copy(sampler.input), output=copy(sampler.output),
                interpolation=sampler.interpolation))
        added.channels.append(AnimationChannel(sampler=len(added.samplers) - 1,
                target=AnimationChannelTarget(node=node_of[bone], path=channel.target.path)))
    model.animations = [a for a in model.animations if a.name != name] + [added]
    model.buffers[0].byteLength = len(blob)
    model.set_binary_blob(bytes(blob))
    model.save(model_path)
    return len(added.channels)


if __name__ == "__main__":
    print("added", sys.argv[3], "with", add_clip(sys.argv[1], sys.argv[2], sys.argv[3]), "channels")
