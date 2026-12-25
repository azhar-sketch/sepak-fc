// Everything that touches the GPU: the painting, the live things over it with
// their shadows, and the ink lines.
import { Context } from "rive/host";
import {
    GPUBindGroup, GPUBindGroupLayout, GPUBindGroupSampler, GPUBindGroupTexture, GPUBindGroupUBO,
    GPUBlendState, GPUBuffer, GPUCanvas, GPUColorAttachment, GPUColorTargetDesc, GPUDepthStencilDesc,
    GPUPassDesc, GPUPipeline, GPUPipelineDesc, GPURenderPass, GPUSampler, GPUShaderModule,
    GPUTexture, GPUTextureDesc, GPUTextureView, GPUTextureViewDesc, GPUVertexAttribute, GPUVertexBufferLayout,
} from "rive/gpu";
import {
    BlendFactor, BufferUsage, ColorWriteMask, CompareFunction, Filter, IndexFormat,
    StoreOp, TextureAspect, TextureFormat, VertexFormat, VertexStepMode, WrapMode,
} from "rive/gpu_enums";
import { Image } from "rive/image";
import { Vector } from "rive/vector";
import { buildCard, buildFarFan, inView } from "./arena";
import { Camera, kPainted } from "./camera";
import { Block, Counts, buildGround, buildPeople, kGrounds } from "./grounds";
import { Mesh } from "./mesh";
import { Net } from "./net";
import { Place } from "./sets";
import { buildYard, yardPeople } from "./town";
import { buildSet, buildCrowd, buildFan, buildTufts, kFanStride, kTuftStride } from "./stadium";

export const kSlots: i32 = 26;     // the ball, the kicker, four in the wall, the keeper; or a whole match with its three officials
export const kGhosts: i32 = 9;     // shapes the kicker leaves behind, after the slots
export const kBones: i32 = 16;
export const kActorBytes: i32 = 1280; // bones, palette, info, sway; a multiple of 256
const kActorUsed: u32 = 1280;
export const kColors: i32 = 14;     // of the palette, which follows the bones at 1024
export const kInfo: usize = 1248;
export const kSway: usize = 1264;
const kFrameBytes: i32 = 288;
const kFxMax: i32 = 1000;
const kFxStride: i32 = 20;
const kShadowW: u32 = 1024;
const kShadowH: u32 = 2048;
// Pixels up the picture: phones with finer screens are scaled up from this,
// coarse ones are drawn finer and scaled down.
const kRowsMin: f32 = 1500;
const kRowsMax: f32 = 1900;
const kClose: f32 = 30;             // metres within which the people of a ground are round

export class MeshBuffers {
    vertices: GPUBuffer;
    indices: GPUBuffer;
    count: u32;

    constructor(mesh: Mesh) {
        this.vertices = new GPUBuffer(BufferUsage.vertex, <u32>mesh.verts.length * 4, mesh.vertexBytes(), true);
        this.indices = new GPUBuffer(BufferUsage.index, <u32>mesh.index.length * 4, mesh.indexBytes(), true);
        this.count = <u32>mesh.index.length;
    }

    // The first `part` indices, or all.
    draw(pass: GPURenderPass, instances: u32 = 1, part: u32 = 0): void {
        pass.setVertexBuffer(0, this.vertices);
        pass.setIndexBuffer(this.indices, <u32>IndexFormat.uint32);
        pass.drawIndexed(part > 0 ? part : this.count, instances);
    }

    release(): void {
        this.vertices.release();
        this.indices.release();
    }
}

function layout(stride: u32, formats: Array<VertexFormat>, sizes: Array<u32>, first: u32, step: VertexStepMode): GPUVertexBufferLayout {
    let out = new GPUVertexBufferLayout();
    out.stride = stride;
    out.stepMode = step;
    let attributes: Array<GPUVertexAttribute> = [];
    let at: u32 = 0;
    for (let i = 0; i < formats.length; i++) {
        attributes.push(new GPUVertexAttribute(formats[i], first + <u32>i, at));
        at += sizes[i];
    }
    out.attributes = attributes;
    return out;
}

export class Gfx {
    canvas: GPUCanvas;
    pixel: f32 = 0.5; // points a drawn pixel covers
    actors: ArrayBuffer = new ArrayBuffer(kActorBytes * (kSlots + kGhosts));
    ghostCount: i32 = 0;
    shown: i32 = -1;       // one bit a slot
    ghostSlot: i32 = 1;    // whose shape the ghosts have
    // The burst behind a strike: its middle in pixels, how strong, how old.
    burstX: f32 = 0;
    burstY: f32 = 0;
    burst: f32 = 0;
    burstAge: f32 = 0;
    burstColor: u32 = 0; // 0xRRGGBB
    meshes: Array<MeshBuffers?> = [];  // of the scenes with one goal
    crew: Array<MeshBuffers?> = [];    // of a match, for the same slots
    match: bool = false;               // the men of a match and not of the scenes with one goal
    ground: bool = false;              // a real ground round them instead of the painting
    whole: bool = false;               // with the end that is behind the camera of a match
    guests: u32 = 0xFFFFFF;            // what the visitors among the people wear, 0xRRGGBB
    film: Array<MeshBuffers?> = [];    // and of a film, while `filming`
    filming: bool = false;
    bare: bool = false;                // a room, with no ground round it
    farNet: Net? = null;               // the net at the other end
    shadowX: f32 = 0;                  // the middle of the shadow map in a match
    shadowZ: f32 = 0;
    line: f32 = 0;                     // how clear the offside line is, 0 to 1
    lineZ: f32 = 0;
    lineSide: f32 = -1;                // -1 when offside is towards z = 0
    fxCount: i32 = 0;

    private frame: ArrayBuffer = new ArrayBuffer(kFrameBytes);
    private post: ArrayBuffer = new ArrayBuffer(kFrameBytes);
    private fx: ArrayBuffer = new ArrayBuffer(kFxMax * kFxStride);
    private frameBuffer: GPUBuffer;
    private postBuffer: GPUBuffer;
    private actorBuffer: GPUBuffer;
    private netBuffer: GPUBuffer;
    private netCount: u32;
    private fxBuffer: GPUBuffer;
    private fans: GPUBuffer;
    private fanCount: u32;
    private stage: MeshBuffers;
    private fan: MeshBuffers;
    private tufts: GPUBuffer;
    private tuftCount: u32;
    private goalCount: u32;
    // The ground of the club at home, built when it is first wanted.
    private arena: MeshBuffers? = null;
    private raised: i32 = -1;
    private counts: Counts = new Counts();
    private card: MeshBuffers? = null;  // someone too far away to be round
    private farFan: MeshBuffers? = null;
    private stands: GPUBuffer? = null;
    private blocks: Array<Block> = [];
    private farNetBuffer: GPUBuffer? = null;
    private farLines: ArrayBuffer = new ArrayBuffer(0);
    private place: MeshBuffers? = null; // what a film puts up
    private placeFans: GPUBuffer? = null;
    private placeBlocks: Array<Block> = [];
    private turf: Image;
    private signs: Image;
    private matchGroup: GPUBindGroup? = null;

    private backPipe: GPUPipeline;
    private tuftPipe: GPUPipeline;
    private setPipe: GPUPipeline;
    private actorPipe: GPUPipeline;
    private ghostDepthPipe: GPUPipeline;
    private ghostPipe: GPUPipeline;
    private crowdPipe: GPUPipeline;
    private netPipe: GPUPipeline;
    private fxPipe: GPUPipeline;
    private shadowActorPipe: GPUPipeline;
    private shadowSetPipe: GPUPipeline;
    private postPipe: GPUPipeline;

    private sky: Image;
    private field: Image;
    badges: Image; // six in a row, as in kKits
    private sceneLayout: GPUBindGroupLayout;
    private sampler: GPUSampler;
    private frameGroup: GPUBindGroup? = null; // once both paintings are decoded
    private actorGroup: GPUBindGroup;
    private shadowFrameGroup: GPUBindGroup;
    private shadowActorGroup: GPUBindGroup;
    private postLayout: GPUBindGroupLayout;
    private postGroup: GPUBindGroup? = null;

    private shadowView: GPUTextureView;
    private color: GPUTexture? = null;
    private depth: GPUTexture? = null;
    private shadowPass: GPUPassDesc = new GPUPassDesc();
    private scenePass: GPUPassDesc = new GPUPassDesc();
    private postPass: GPUPassDesc = new GPUPassDesc();
    private offsets: Array<Array<u32>> = [];

    constructor(canvas: GPUCanvas, scene: GPUShaderModule, shadow: GPUShaderModule, post: GPUShaderModule, net: Net, sky: Image, field: Image, badges: Image, turf: Image, signs: Image) {
        this.signs = signs;
        this.canvas = canvas;
        this.turf = turf;
        this.sky = sky;
        this.field = field;
        this.badges = badges;
        let stage = new Mesh();
        this.goalCount = buildSet(stage);
        this.stage = new MeshBuffers(stage);
        let fan = new Mesh();
        buildFan(fan);
        this.fan = new MeshBuffers(fan);
        let fans = buildCrowd();
        this.fans = new GPUBuffer(BufferUsage.vertex, <u32>fans.byteLength, fans, true);
        this.fanCount = <u32>(fans.byteLength / kFanStride);

        let tufts = buildTufts();
        this.tufts = new GPUBuffer(BufferUsage.vertex, <u32>tufts.byteLength, tufts, true);
        this.tuftCount = <u32>(tufts.byteLength / kTuftStride);

        this.frameBuffer = new GPUBuffer(BufferUsage.uniform, kFrameBytes);
        this.postBuffer = new GPUBuffer(BufferUsage.uniform, kFrameBytes);
        this.actorBuffer = new GPUBuffer(BufferUsage.uniform, kActorBytes * (kSlots + kGhosts));
        this.netBuffer = new GPUBuffer(BufferUsage.vertex, <u32>net.lines.byteLength, net.lines);
        this.netCount = <u32>(net.lines.byteLength / 32);
        this.fxBuffer = new GPUBuffer(BufferUsage.vertex, kFxMax * kFxStride);

        // Shadow map of the pitch, seen from above.
        let shadowDesc = new GPUTextureDesc();
        shadowDesc.width = kShadowW;
        shadowDesc.height = kShadowH;
        shadowDesc.format = TextureFormat.rgba8unorm;
        shadowDesc.renderTarget = true;
        this.shadowView = new GPUTexture(shadowDesc).view();
        this.sampler = new GPUSampler(
            Filter.linear, Filter.linear, Filter.nearest, WrapMode.clampToEdge, WrapMode.clampToEdge);

        let person = layout(32, [VertexFormat.float3, VertexFormat.float3, VertexFormat.uint8x4, VertexFormat.uint8x4],
            [12, 12, 4, 4], 0, VertexStepMode.vertex);
        let thing = layout(32, [VertexFormat.float3, VertexFormat.float3, VertexFormat.unorm8x4, VertexFormat.uint8x4],
            [12, 12, 4, 4], 0, VertexStepMode.vertex);
        let fanAt = layout(<u32>kFanStride, [VertexFormat.float4, VertexFormat.unorm8x4, VertexFormat.unorm8x4, VertexFormat.unorm8x4],
            [16, 4, 4, 4], 4, VertexStepMode.instance);
        let cord = layout(32, [VertexFormat.float4, VertexFormat.float4], [16, 16], 0, VertexStepMode.instance);
        let tuft = layout(<u32>kTuftStride, [VertexFormat.float4], [16], 0, VertexStepMode.instance);
        let square = layout(<u32>kFxStride, [VertexFormat.float4, VertexFormat.unorm8x4], [16, 4], 0, VertexStepMode.instance);

        let g0 = GPUBindGroupLayout.fromShader(scene, 0)!;
        let g1 = GPUBindGroupLayout.fromShader(scene, 1, [0])!;
        this.sceneLayout = g0;
        this.backPipe = pipe(scene, "vsBack", "fsBack", [], [g0], true, false);
        this.tuftPipe = pipe(scene, "vsTuft", "fsTuft", [tuft], [g0], true, false);
        this.setPipe = pipe(scene, "vsSet", "fsSet", [thing], [g0], true, false);
        this.actorPipe = pipe(scene, "vsActor", "fsActor", [person], [g0, g1], true, false);
        // Depth first, so that only the nearest side of a ghost gets its colour.
        this.ghostDepthPipe = pipe(scene, "vsGhost", "fsGhost", [person], [g0, g1], true, false, false);
        this.ghostPipe = pipe(scene, "vsGhost", "fsGhost", [person], [g0, g1], false, true);
        this.crowdPipe = pipe(scene, "vsCrowd", "fsCrowd", [person, fanAt], [g0], true, false);
        this.netPipe = pipe(scene, "vsNet", "fsNet", [cord], [g0], false, true);
        this.actorGroup = new GPUBindGroup(g1, [new GPUBindGroupUBO(0, this.actorBuffer, 0, kActorUsed)]);

        let s0 = GPUBindGroupLayout.fromShader(shadow, 0)!;
        let s1 = GPUBindGroupLayout.fromShader(shadow, 1, [0])!;
        this.shadowActorPipe = flat(shadow, "vsActor", [person], [s0, s1], TextureFormat.rgba8unorm);
        this.shadowSetPipe = flat(shadow, "vsSet", [thing], [s0], TextureFormat.rgba8unorm);
        this.shadowFrameGroup = new GPUBindGroup(s0, [new GPUBindGroupUBO(0, this.frameBuffer)]);
        this.shadowActorGroup = new GPUBindGroup(s1, [new GPUBindGroupUBO(0, this.actorBuffer, 0, kActorUsed)]);

        let p0 = GPUBindGroupLayout.fromShader(post, 0)!;
        this.postLayout = p0;
        this.postPipe = flat(post, "vs", [], [p0], <TextureFormat>canvas.format);
        this.fxPipe = flat(post, "vsFx", [square], [p0], <TextureFormat>canvas.format, "fsFx");

        for (let i = 0; i < kSlots; i++) {
            this.meshes.push(null);
            this.crew.push(null);
            this.film.push(null);
        }
        for (let i = 0; i < kSlots + kGhosts; i++) {
            this.offsets.push([<u32>(i * kActorBytes)]);
        }
        let shadowColor = new GPUColorAttachment();
        shadowColor.view = this.shadowView;
        shadowColor.clearA = 0;
        this.shadowPass.color = [shadowColor];
        this.shadowPass.label = "ground shadows";
        this.scenePass.label = "scene";
        this.postPass.color = [new GPUColorAttachment()];
        this.postPass.label = "outlines";
    }

    static create(context: Context, net: Net): Gfx? {
        let canvas = context.gpuCanvas();
        let scene = context.shader("shaders/scene");
        let shadow = context.shader("shaders/shadow");
        let post = context.shader("shaders/post");
        let sky = context.image("sky");
        let field = context.image("field");
        let badges = context.image("badges");
        let turf = context.image("turf");
        let signs = context.image("signs");
        if (canvas == null || scene == null || shadow == null || post == null || sky == null || field == null || badges == null || turf == null || signs == null) {
            return null;
        }
        return new Gfx(canvas, scene, shadow, post, net, sky, field, badges, turf, signs);
    }

    // The paintings decode after the start; true once they are here.
    get ready(): bool {
        if (this.frameGroup != null) {
            return true;
        }
        if (this.sky.width == 0 || this.field.width == 0 || this.badges.width == 0 || this.turf.width == 0 || this.signs.width == 0) {
            return false;
        }
        let sky = this.sky.view();
        let field = this.field.view();
        let badges = this.badges.view();
        let turf = this.turf.view();
        let signs = this.signs.view();
        if (sky == null || field == null || badges == null || turf == null || signs == null) {
            return false;
        }
        this.frameGroup = new GPUBindGroup(this.sceneLayout, [new GPUBindGroupUBO(0, this.frameBuffer)],
            [new GPUBindGroupTexture(1, this.shadowView), new GPUBindGroupTexture(3, sky), new GPUBindGroupTexture(4, field), new GPUBindGroupTexture(5, badges), new GPUBindGroupTexture(6, signs)],
            [new GPUBindGroupSampler(2, this.sampler)]);
        // The same, with grass that repeats where the painting was.
        let again = new GPUSampler(Filter.linear, Filter.linear, Filter.nearest, WrapMode.repeat, WrapMode.repeat);
        this.matchGroup = new GPUBindGroup(this.sceneLayout, [new GPUBindGroupUBO(0, this.frameBuffer)],
            [new GPUBindGroupTexture(1, this.shadowView), new GPUBindGroupTexture(3, sky), new GPUBindGroupTexture(4, turf), new GPUBindGroupTexture(5, badges), new GPUBindGroupTexture(6, signs)],
            [new GPUBindGroupSampler(2, again)]);
        return true;
    }

    // Puts up the ground of a club, one of kKits, in place of the last one; or
    // the pitch it trains on.
    raise(club: i32, yard: bool = false): void {
        let key = club + (yard ? 100 : 0);
        if (this.raised == key) {
            return;
        }
        this.raised = key;
        if (this.arena != null) {
            this.arena!.release();
            this.stands!.release();
        } else {
            let fan = new Mesh();
            buildFarFan(fan);
            this.farFan = new MeshBuffers(fan);
            let card = new Mesh();
            buildCard(card);
            this.card = new MeshBuffers(card);
        }
        let g = kGrounds[club];
        let m = new Mesh();
        this.counts = yard ? buildYard(m, club) : buildGround(m, g, club);
        this.arena = new MeshBuffers(m);
        this.blocks = [];
        let people = yard ? yardPeople(this.blocks) : buildPeople(g, this.blocks);
        this.stands = new GPUBuffer(BufferUsage.vertex, <u32>people.byteLength, people, true);
    }

    // Puts up a place for a film, or with null takes the last one down.
    stand(p: Place?): void {
        if (this.place != null) {
            this.place!.release();
            this.place = null;
        }
        if (this.placeFans != null) {
            this.placeFans!.release();
            this.placeFans = null;
        }
        this.placeBlocks = [];
        if (p == null) {
            return;
        }
        this.place = new MeshBuffers(p.mesh);
        if (p.people.length > 0) {
            let bytes = p.bytes;
            this.placeFans = new GPUBuffer(BufferUsage.vertex, <u32>bytes.byteLength, bytes, true);
            this.placeBlocks = p.blocks;
        }
    }

    // The meshes that go with the slots now.
    private get list(): Array<MeshBuffers?> { return this.filming ? this.film : this.match ? this.crew : this.meshes; }

    resize(width: f32, height: f32, scale: f32): void {
        let rows = Mathf.min(Mathf.max(height * scale, kRowsMin), kRowsMax);
        let h = <u32>rows;
        let w = <u32>Mathf.max(1, Mathf.round(rows * width / height));
        this.pixel = height / rows;
        if (this.color != null && this.canvas.width == w && this.canvas.height == h) {
            return;
        }
        this.canvas.resize(w, h);
        let oldColor = this.color;
        let oldDepth = this.depth;
        let oldGroup = this.postGroup;
        let desc = new GPUTextureDesc();
        desc.width = w;
        desc.height = h;
        desc.format = TextureFormat.rgba8unorm;
        desc.renderTarget = true;
        let color = new GPUTexture(desc);
        let deep = new GPUTextureDesc();
        deep.width = w;
        deep.height = h;
        deep.format = TextureFormat.depth32float;
        deep.renderTarget = true;
        let depth = new GPUTexture(deep);
        let colorView = color.view();
        let look = new GPUTextureViewDesc();
        look.aspect = TextureAspect.depthOnly;
        this.color = color;
        this.depth = depth;
        let attach = new GPUColorAttachment();
        attach.view = colorView;
        attach.clearR = 0.035;
        attach.clearG = 0.04;
        attach.clearB = 0.10;
        attach.clearA = 0;
        this.scenePass.color = [attach];
        this.scenePass.depthView = depth.view();
        this.scenePass.depthStoreOp = StoreOp.store;
        this.postGroup = new GPUBindGroup(this.postLayout,
            [new GPUBindGroupUBO(0, this.postBuffer), new GPUBindGroupUBO(3, this.frameBuffer)],
            [new GPUBindGroupTexture(1, colorView), new GPUBindGroupTexture(2, depth.view(look))]);
        if (oldGroup != null) {
            oldGroup.release();
        }
        if (oldColor != null) {
            oldColor.release();
        }
        if (oldDepth != null) {
            oldDepth.release();
        }
    }

    // One mark in the 3D scene: a dot, a leaf (size + 1) or a star (size + 2).
    // `color` is 0xAABBGGRR.
    spark(p: Vector, size: f32, color: u32): void {
        if (this.fxCount >= kFxMax) {
            return;
        }
        let at = changetype<usize>(this.fx) + <usize>(this.fxCount * kFxStride);
        store<f32>(at, p.x);
        store<f32>(at, p.y, 4);
        store<f32>(at, p.z, 8);
        store<f32>(at, size, 12);
        store<u32>(at, color, 16);
        this.fxCount++;
    }

    // `home` is the camera the backdrop was painted for. Things further than
    // `focus` metres go soft by `blur`, from 0 to 1.
    draw(camera: Camera, home: Camera, net: Net, time: f32, joy: f32, flash: f32, focus: f32, blur: f32): void {
        let f = changetype<usize>(this.frame);
        camera.vp.writeToBuffer(this.frame, 0);
        vec4(f + 64, -0.560, 0.720, 0.410, this.ground ? 1 : 0);
        vec4(f + 80, camera.eye.x, camera.eye.y, camera.eye.z, 0);
        vec4(f + 96, time, joy, <f32>this.canvas.width, <f32>this.canvas.height);
        if (this.ground) {
            vec4(f + 112, this.shadowX, this.shadowZ, this.match || this.filming ? 12 : 8.5, this.match || this.filming ? 24 : 16.5);
        } else {
            vec4(f + 112, 0, 12.5, 8.5, 16.5);
        }
        let lens = camera.lens;
        let rows = <f32>this.canvas.height;
        vec4(f + 128, camera.near, camera.far, lens * rows * 0.5, 0);
        let wide = camera.width / camera.height / lens;
        vec4(f + 144, camera.right.x * wide, camera.right.y * wide, camera.right.z * wide, 0);
        vec4(f + 160, camera.up.x / lens, camera.up.y / lens, camera.up.z / lens, 0);
        vec4(f + 176, camera.forward.x, camera.forward.y, camera.forward.z, 0);
        let k: f32 = 0.5 / kPainted;
        if (this.ground) {
            vec4(f + 192, this.lineZ, this.lineSide, this.match ? this.line : 0, 1);
            vec4(f + 208, <f32>((this.guests >> 16) & 255) / 255, <f32>((this.guests >> 8) & 255) / 255, <f32>(this.guests & 255) / 255, 0);
        } else {
            vec4(f + 192, home.eye.x, home.eye.y, home.eye.z, 0);
            vec4(f + 208, home.right.x * k, home.right.y * k, home.right.z * k, 0);
        }
        vec4(f + 224, home.up.x * k, home.up.y * k, home.up.z * k, 0);
        vec4(f + 240, home.forward.x, home.forward.y, home.forward.z, 0);
        this.frameBuffer.update(0, this.frame);
        let p = changetype<usize>(this.post);
        vec4(p, <f32>this.canvas.width, rows, flash, Mathf.max(rows / 1688 * 3.0, 1));
        vec4(p + 16, camera.near, camera.far, focus, blur);
        vec4(p + 32, this.burstX, this.burstY, this.burst, this.burstAge);
        let c = this.burstColor;
        vec4(p + 48, <f32>((c >> 16) & 255) / 255, <f32>((c >> 8) & 255) / 255, <f32>(c & 255) / 255, 0);
        this.postBuffer.update(0, this.post);
        this.actorBuffer.update(0, this.actors);
        this.netBuffer.update(0, net.lines);
        if (this.fxCount > 0) {
            this.fxBuffer.update(0, this.fx, 0, <u32>(this.fxCount * kFxStride));
        }

        let stage = this.ground ? this.arena! : this.stage;
        let group = this.ground ? this.matchGroup! : this.frameGroup!;
        if (this.ground && !this.bare) {
            this.turnNet();
        }
        let pass = this.canvas.beginRenderPass(this.shadowPass);
        if (!this.bare) {
            pass.setPipeline(this.shadowSetPipe);
            pass.setBindGroup(0, this.shadowFrameGroup);
            stage.draw(pass, 1, this.ground ? this.counts.goals : this.goalCount);
        }
        pass.setPipeline(this.shadowActorPipe);
        pass.setBindGroup(0, this.shadowFrameGroup);
        this.drawActors(pass, this.shadowActorGroup);
        pass.finish();

        pass = this.canvas.beginRenderPass(this.scenePass);
        // Nearest things first, the painting last: it only fills what is left.
        pass.setPipeline(this.actorPipe);
        pass.setBindGroup(0, group);
        this.drawActors(pass, this.actorGroup);
        if (!this.ground) {
            pass.setPipeline(this.tuftPipe);
            pass.setBindGroup(0, group);
            pass.setVertexBuffer(0, this.tufts);
            pass.draw(9, this.tuftCount);
        }
        pass.setPipeline(this.setPipe);
        pass.setBindGroup(0, group);
        if (!this.bare) {
            stage.draw(pass, 1, this.ground && !this.whole ? this.counts.play : 0);
        }
        if (this.filming && this.place != null) {
            this.place!.draw(pass);
        }
        pass.setPipeline(this.crowdPipe);
        pass.setBindGroup(0, group);
        if (this.filming && this.placeFans != null) {
            this.drawCrowd(pass, camera, this.placeBlocks, this.placeFans!, true);
        }
        if (this.bare) {
            // Nobody else.
        } else if (this.ground) {
            this.drawCrowd(pass, camera, this.blocks, this.stands!, this.whole);
        } else {
            pass.setVertexBuffer(1, this.fans);
            this.fan.draw(pass, this.fanCount);
        }
        pass.setPipeline(this.backPipe);
        pass.setBindGroup(0, group);
        pass.draw(3);
        if (this.ghostCount > 0) {
            this.drawGhosts(pass, this.ghostDepthPipe);
            this.drawGhosts(pass, this.ghostPipe);
        }
        if (!this.bare) {
            pass.setPipeline(this.netPipe);
            pass.setBindGroup(0, group);
            pass.setVertexBuffer(0, this.netBuffer);
            pass.draw(6, this.netCount);
        }
        if (this.ground && !this.bare) {
            pass.setVertexBuffer(0, this.farNetBuffer!);
            pass.draw(6, this.netCount);
        }
        pass.finish();

        pass = this.canvas.beginRenderPass(this.postPass);
        pass.setPipeline(this.postPipe);
        pass.setBindGroup(0, this.postGroup!);
        pass.draw(3);
        if (this.fxCount > 0) {
            pass.setPipeline(this.fxPipe);
            pass.setBindGroup(0, this.postGroup!);
            pass.setVertexBuffer(0, this.fxBuffer);
            pass.draw(6, <u32>this.fxCount);
        }
        pass.finish();
    }

    private drawCrowd(pass: GPURenderPass, camera: Camera, blocks: Array<Block>, people: GPUBuffer, whole: bool): void {
        for (let i = 0; i < blocks.length; i++) {
            let b = blocks[i];
            if (b.count > 0 && (whole || !b.near) && inView(camera, b.at, b.wide)) {
                pass.setVertexBuffer(1, people, <u32>(b.first * kFanStride));
                // A longer lens brings them nearer.
                let away = (b.at - camera.eye).length() * 3 / camera.lens;
                (b.legs ? this.fan : away < kClose ? this.farFan! : this.card!).draw(pass, <u32>b.count);
            }
        }
    }

    // The second net, carried to its end of the pitch.
    private turnNet(): void {
        let from = this.farNet!.lines;
        if (this.farNetBuffer == null) {
            this.farLines = new ArrayBuffer(from.byteLength);
            this.farNetBuffer = new GPUBuffer(BufferUsage.vertex, <u32>from.byteLength);
        }
        let a = changetype<usize>(from);
        let b = changetype<usize>(this.farLines);
        for (let i = 0; i < from.byteLength; i += 16) {
            vec4(b + i, -load<f32>(a + i), load<f32>(a + i, 4), 72 - load<f32>(a + i, 8), load<f32>(a + i, 12));
        }
        this.farNetBuffer!.update(0, this.farLines);
    }

    private drawGhosts(pass: GPURenderPass, pipe: GPUPipeline): void {
        pass.setPipeline(pipe);
        pass.setBindGroup(0, this.ground ? this.matchGroup! : this.frameGroup!);
        for (let i = 0; i < this.ghostCount; i++) {
            pass.setBindGroup(1, this.actorGroup, this.offsets[kSlots + i]);
            this.list[this.ghostSlot]!.draw(pass);
        }
    }

    private drawActors(pass: GPURenderPass, group: GPUBindGroup): void {
        let list = this.list;
        for (let i = 0; i < kSlots; i++) {
            let mesh = list[i];
            if (mesh != null && (this.shown >> i & 1) != 0) {
                pass.setBindGroup(1, group, this.offsets[i]);
                mesh.draw(pass);
            }
        }
    }
}

export function vec4(at: usize, x: f32, y: f32, z: f32, w: f32): void {
    store<f32>(at, x);
    store<f32>(at, y, 4);
    store<f32>(at, z, 8);
    store<f32>(at, w, 12);
}

// A pipeline of the scene pass. See-through ones leave depth and ids alone.
function pipe(shader: GPUShaderModule, vs: string, fs: string, buffers: Array<GPUVertexBufferLayout>,
              groups: Array<GPUBindGroupLayout?>, solid: bool, blend: bool, paint: bool = true): GPUPipeline {
    let desc = new GPUPipelineDesc();
    desc.vertexModule = shader;
    desc.vertexEntryPoint = vs;
    desc.fragmentEntryPoint = fs;
    desc.vertexBuffers = buffers;
    desc.bindGroupLayouts = groups;
    let target = new GPUColorTargetDesc();
    target.format = TextureFormat.rgba8unorm;
    if (blend) {
        let state = new GPUBlendState();
        state.srcColor = BlendFactor.srcAlpha;
        state.dstColor = BlendFactor.oneMinusSrcAlpha;
        target.blend = state;
        target.writeMask = <u32>ColorWriteMask.red | <u32>ColorWriteMask.green | <u32>ColorWriteMask.blue;
    }
    if (!paint) {
        target.writeMask = 0;
    }
    desc.colorTargets = [target];
    let depth = new GPUDepthStencilDesc();
    depth.format = TextureFormat.depth32float;
    depth.compare = CompareFunction.lessEqual;
    depth.write = solid;
    desc.depthStencil = depth;
    return new GPUPipeline(desc);
}

function flat(shader: GPUShaderModule, vs: string, buffers: Array<GPUVertexBufferLayout>,
              groups: Array<GPUBindGroupLayout?>, format: TextureFormat, fs: string = ""): GPUPipeline {
    let desc = new GPUPipelineDesc();
    desc.vertexModule = shader;
    desc.vertexEntryPoint = vs;
    if (fs.length == 0 && vs == "vs") {
        desc.fragmentEntryPoint = "fs";
    }
    desc.vertexBuffers = buffers;
    desc.bindGroupLayouts = groups;
    let target = new GPUColorTargetDesc();
    target.format = format;
    if (fs.length > 0) {
        desc.fragmentEntryPoint = fs;
        let state = new GPUBlendState();
        state.srcColor = BlendFactor.srcAlpha;
        state.dstColor = BlendFactor.oneMinusSrcAlpha;
        target.blend = state;
        target.writeMask = <u32>ColorWriteMask.red | <u32>ColorWriteMask.green | <u32>ColorWriteMask.blue;
    }
    desc.colorTargets = [target];
    return new GPUPipeline(desc);
}
