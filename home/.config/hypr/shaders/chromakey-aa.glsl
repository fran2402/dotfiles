// Chromakey with anti-aliased edges, for Hypr-DarkWindow.
//
// The built-in chromakey only keys pixels that match bkg, so the anti-aliased
// fringe around text (a blend of text colour and bkg) stays opaque and shows as
// a dark halo. Here a fringe pixel is recognised as lying on the line between bkg
// and a nearby text pixel: c = bkg + t * (text - bkg). It is then redrawn as the
// text colour at alpha t over the keyed background, which removes the halo.
// Pixels that are not such a blend (UI surfaces, images) are left untouched.

uniform vec3 bkg;
uniform float similarity;    // Per-channel tolerance for "this pixel is background".
uniform float tolerance;     // Max distance from the bkg->text line to count as a fringe.
uniform float targetOpacity; // Opacity of keyed background.

// The plugin's x_Texture/x_TextureOffset ignore their coordinate and always return
// the current pixel, so sample Hyprland's window texture directly.
vec4 sampleOffset(vec2 pixelOffset) {
    return texture(tex, x_TexCoord + pixelOffset / x_WindowSize);
}

void windowShader(inout vec4 color) {
    float a = max(color.a, 0.0001);
    vec3 c = color.rgb / a;
    float fade = x_FadeIn - x_FadeOut;
    float T = mix(1.0, targetOpacity, fade);

    vec3 cd = c - bkg;
    if (all(lessThanEqual(abs(cd), vec3(similarity)))) {
        color = vec4(bkg * T, T) * color.a;
        return;
    }

    // Find the most saturated neighbour (radius 2) that c is a blend towards.
    float bestT = 1.0;
    vec3 bestFg = c;
    float bestLen = 0.0;
    for (int x = -2; x <= 2; x++) {
        for (int y = -2; y <= 2; y++) {
            if (x == 0 && y == 0)
                continue;
            vec4 s = sampleOffset(vec2(float(x), float(y)));
            vec3 n = s.rgb / max(s.a, 0.0001);
            vec3 d = n - bkg;
            float len2 = dot(d, d);
            if (len2 <= bestLen || len2 < 0.0025)
                continue;
            float t = dot(cd, d) / len2;
            if (t <= 0.0 || t >= 0.98)
                continue;
            if (length(cd - t * d) > tolerance)
                continue;
            bestT = t;
            bestFg = n;
            bestLen = len2;
        }
    }

    if (bestLen == 0.0)
        return;

    // Text colour at alpha t over the keyed background (premultiplied).
    vec3 rgb = bestT * bestFg + (1.0 - bestT) * T * bkg;
    float outA = bestT + (1.0 - bestT) * T;
    color = mix(color, vec4(rgb, outA) * color.a, fade);
}
