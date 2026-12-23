"""Compile a bounded GLSL fragment subset from optimized SPIR-V to native C."""
import hashlib
import json
from pathlib import Path
import re
import shutil
import subprocess
import sys
import tempfile

BUILTIN = Path(__file__).resolve().parents[1] / "adapters/graphics/shaders"
BINARY = dict(OpFAdd="+", OpFSub="-", OpFMul="*", OpFDiv="/", OpVectorTimesScalar="*",
              OpFOrdLessThan="<", OpFOrdGreaterThan=">", OpFOrdEqual="==",
              OpFOrdGreaterThanEqual=">=", OpFOrdLessThanEqual="<=", OpFOrdNotEqual="!=",
              OpLogicalAnd="&&", OpLogicalOr="||")
FUNCS = dict(Sin="sinf", Cos="cosf", Tan="tanf", Asin="asinf", Acos="acosf",
             Atan="atanf", Atan2="atan2f", Pow="powf", Exp="expf", Log="logf",
             Exp2="exp2f", Log2="log2f", Sqrt="sqrtf", InverseSqrt="ov_rsqrt",
             FAbs="fabsf", Floor="floorf", Ceil="ceilf", Round="roundf",
             Fract="ov_fract", FMin="fminf", FMax="fmaxf", FClamp="ov_clamp",
             FMix="ov_mix", Step="ov_step", SmoothStep="ov_smooth", Fma="fmaf",
             FSign="ov_sign", Trunc="truncf", OpFMod="ov_mod")


def assembly(path):
    src = path.read_bytes()
    if b'\0' in src or len(src) > 131072:
        raise ValueError("invalid or oversized shader source")
    cache = BUILTIN / (hashlib.sha256(src).hexdigest() + ".spvasm")
    if cache.exists():
        return cache.read_text()
    if not all(shutil.which(x) for x in ("glslangValidator", "spirv-dis")):
        raise ValueError("custom .frag files require glslangValidator and spirv-dis on PATH")
    with tempfile.TemporaryDirectory() as tmp:
        binary = Path(tmp) / "shader.spv"
        subprocess.run(["glslangValidator", "-G", "--auto-map-locations", "--auto-map-bindings",
                        "-Os", "-o", binary, path.resolve()], check=True)
        return subprocess.check_output(["spirv-dis", "--raw-id", "--no-header", binary], text=True)


def compile_fragment(asm):
    names, widths, pointers, values, constants = {}, {}, {}, {}, {}
    uniforms, lines = [], ["Pixel result={0}; int predecessor=0;"]
    floats, samplers = set(), set()
    current = None
    stores = 0

    def label(v):
        return str(int(v[1:]))

    out = None
    def get(v, i):
        items = values[v]
        return items[0 if len(items)==1 else i]
    def dot(a,b):
        return "("+"+".join(f"({x}*{y})" for x,y in zip(a,b))+")"
    for line in asm.splitlines():
        parts = line.split()
        if not parts or parts[0].startswith(";"):
            continue
        dest = None
        if parts[0].startswith("%"):
            dest = parts[0]
            parts = parts[2:]
        op, *args = parts
        if op in ("OpCapability","OpExtInstImport","OpMemoryModel","OpEntryPoint","OpExecutionMode",
                  "OpSource","OpSourceExtension","OpDecorate","OpTypeVoid","OpTypeFunction",
                  "OpFunction","OpFunctionEnd","OpSelectionMerge"):
            continue
        if op == "OpTypeImage":
            if args[1:6] != ["2D","0","0","0","1"]:
                raise ValueError("only sampler2D is supported")
            continue
        if op == "OpTypeSampledImage":
            samplers.add(dest)
            continue
        if op == "OpLabel":
            current=label(dest)
            lines.append(f"block{current}: ;")
            continue
        if op in ("OpBranch", "OpBranchConditional"):
            lines.append(f"predecessor={current};")
            if op=="OpBranchConditional":
                lines.append(f"if ({get(args[0],0)}) goto block{label(args[1])};")
                lines.append(f"goto block{label(args[2])};")
            else:
                lines.append(f"goto block{label(args[0])};")
            continue
        if op=="OpKill":
            lines.append("return (Pixel){0};")
            continue
        if op=="OpReturn":
            lines.append("return result;")
            continue
        if op == "OpName":
            names[args[0]] = args[1].strip('"')
            continue
        if op in ("OpTypeFloat","OpTypeInt","OpTypeBool"):
            if op=="OpTypeFloat":
                if args!=["32"]:
                    raise ValueError("only float32 is supported")
                floats.add(dest)
            widths[dest] = 1
            continue
        if op == "OpTypeVector":
            if args[0] in floats:
                floats.add(dest)
            widths[dest] = int(args[1])
            continue
        if op == "OpTypePointer":
            pointers[dest] = args[1]
            continue
        if op == "OpVariable":
            name = names.get(dest,"")
            kind = pointers[args[0]]
            n = widths.get(kind,0)
            if args[1]=="Output" and n==4 and kind in floats and out is None:
                out = dest
                continue
            if args[1]=="Input" and (name,n) in (("fragTexCoord",2),("fragColor",4),("gl_FragCoord",4)):
                values[dest] = [f"{name}[{i}]" for i in range(n)]
            elif args[1]=="UniformConstant" and name=="texture0" and kind in samplers:
                values[dest] = ["sampler"]
            elif args[1]=="UniformConstant" and kind in floats and name and len(uniforms)<32:
                values[dest] = [f"u[{len(uniforms)}][{i}]" for i in range(n)]
                uniforms.append((name,n))
            else:
                raise ValueError(f"unsupported variable {name}: {line}")
            continue
        if op=="OpStore" and args[0]==out:
            if len(values[args[1]])!=4:
                raise ValueError("expected vec4 result")
            stores+=1
            lines.append("result=(Pixel){"+",".join(values[args[1]])+"};")
            continue
        if op=="OpLoad":
            values[dest]=values[args[1]]
            continue
        if op=="OpConstant":
            v = float(args[1])
            if not (-3.403e38 < v < 3.403e38):
                raise ValueError("invalid number")
            constants[dest] = v
            values[dest] = [f"({v!r}f)"]
            continue
        if op=="OpAccessChain" and len(args)==3:
            values[dest]=[values[args[1]][int(constants[args[2]])]]
            continue
        if op=="OpCompositeExtract" and len(args)==3:
            values[dest]=[values[args[1]][int(args[2])]]
            continue
        if op=="OpVectorShuffle":
            pool=values[args[1]]+values[args[2]]
            values[dest]=[pool[int(i)] for i in args[3:]]
            continue
        if op in ("OpConstantComposite","OpCompositeConstruct"):
            values[dest]=sum((values[v] for v in args[1:]),[])
            continue
        if not dest or not args or args[0] not in widths:
            raise ValueError(f"unsupported instruction: {line.strip()}")
        width=widths[args[0]]
        operands=args[1:]
        if op=="OpExtInst":
            op=operands[1]
            operands=operands[2:]
        ident="v"+str(int(dest[1:]))
        if op=="OpPhi":
            choices=[]
            for i in range(width):
                expr="0.f"
                for v,block in zip(operands[::2],operands[1::2]):
                    expr=f"(predecessor=={label(block)}?{get(v,i)}:{expr})"
                choices.append(f"{ident}_{i}")
                lines.append(f"float {choices[-1]}={expr};")
            values[dest]=choices
            continue
        if op=="OpImageSampleImplicitLod" and len(operands)==2 and values[operands[0]]==["sampler"]:
            lines.append(f"Pixel {ident}=ov_sample(tex,{','.join(values[operands[1]])});")
            values[dest]=[f"{ident}[{i}]" for i in range(4)]
            continue
        result=[]
        for i in range(width):
            x=[get(v,i) for v in operands]
            if op in BINARY:
                expr=x[0]+BINARY[op]+x[1]
            elif op=="OpFNegate":
                expr="-"+x[0]
            elif op=="OpSelect":
                expr=f"{x[0]}?{x[1]}:{x[2]}"
            elif op in FUNCS:
                expr=FUNCS[op]+"("+",".join(x)+")"
            elif op=="OpDot":
                expr=dot(*[values[v] for v in operands])
            elif op in ("Length","Normalize","Distance"):
                a=values[operands[0]]
                if op=="Distance":
                    a=[f"({u}-{v})" for u,v in zip(a,values[operands[1]])]
                length=f"sqrtf({dot(a,a)})"
                expr=x[0]+"/"+length if op=="Normalize" else length
            else:
                raise ValueError(f"unsupported instruction {op}: {line.strip()}")
            result.append(f"{ident}_{i}")
            lines.append(f"float {result[-1]}={expr};")
        values[dest]=result
    if not stores or not lines[-1].startswith("return "):
        raise ValueError("expected one vec4 output")
    return uniforms, "\n".join(lines)


def generate(folder, output):
    entries=[]
    code=[]
    files={p.name:p for p in BUILTIN.glob("*.frag")}
    files.update({p.name:p for p in folder.glob("*.frag")})
    for idx,(name,path) in enumerate(sorted(files.items())):
        try:
            uniforms,body=compile_fragment(assembly(path))
        except (IndexError,KeyError,ValueError,subprocess.CalledProcessError) as exc:
            sys.exit(f"{path}: unsupported Violet fragment shader: {exc}")
        code.append(f"static Pixel shader{idx}(const float u[][4],const Sampler *tex,Pixel fragTexCoord,Pixel fragColor,Pixel gl_FragCoord){{\n{body}\n}}")
        params=",".join("{"+json.dumps(n)+","+str(k)+"}" for n,k in uniforms)
        entries.append("{"+json.dumps(name)+","+json.dumps(path.read_bytes().decode())+
                       f",shader{idx},{len(uniforms)},"+"{"+params+"}}")
    output.write_text("\n".join(code)+"\nstatic const Program programs[]={\n"+",\n".join(entries)+"\n};\n")


if __name__=="__main__":
    generate(Path(sys.argv[1]),Path(sys.argv[2]))
