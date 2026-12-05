`timescale 1ns/1ps

// Lookup-table approximation of exp(x) for x <= 0.
// Input domain: -8 <= x <= 0. Values below -8 are mapped to +0.
// The address is floor(abs(x) * 32), giving 1/32 input spacing.
// This is a deliberately simple first approximation; no interpolation.
// Output is IEEE-754 FP32. Positive inputs are outside the module contract.
module fp32_exp_lut (
    input  wire [31:0] x,
    output reg  [31:0] result
);
    reg [7:0] exponent;
    reg [23:0] significand;
    reg [8:0] address;
    integer shift_amount;

    always @* begin
        exponent = x[30:23];
        significand = {1'b1, x[22:0]};
        address = 9'd0;
        shift_amount = 0;
        result = 32'h3F800000; // exp(0) = 1.0

        if (x[31] == 1'b0) begin
            // Only non-positive inputs are valid for this kernel datapath.
            result = 32'b0;
        end else if (exponent == 8'h00) begin
            // Negative zero or tiny subnormal: exp(x) approximately 1.
            result = 32'h3F800000;
        end else if (exponent == 8'hff) begin
            // NaN / infinity are outside the initial supported scope.
            result = 32'b0;
        end else if (exponent >= 8'd131) begin
            // |x| >= 8: exp(x) is small; clamp to zero in this first version.
            result = 32'b0;
        end else begin
            // For normalized FP32:
            // floor(|x| * 32) = significand >> (145 - exponent).
            shift_amount = 145 - exponent;
            address = significand >> shift_amount;
            case (address)
            9'd0: result = 32'h3f800000;
            9'd1: result = 32'h3f781fab;
            9'd2: result = 32'h3f707d60;
            9'd3: result = 32'h3f691735;
            9'd4: result = 32'h3f61eb51;
            9'd5: result = 32'h3f5af7e9;
            9'd6: result = 32'h3f543b41;
            9'd7: result = 32'h3f4db3a8;
            9'd8: result = 32'h3f475f7d;
            9'd9: result = 32'h3f413d2b;
            9'd10: result = 32'h3f3b4b29;
            9'd11: result = 32'h3f3587fc;
            9'd12: result = 32'h3f2ff231;
            9'd13: result = 32'h3f2a8863;
            9'd14: result = 32'h3f254939;
            9'd15: result = 32'h3f203361;
            9'd16: result = 32'h3f1b4598;
            9'd17: result = 32'h3f167ea0;
            9'd18: result = 32'h3f11dd4a;
            9'd19: result = 32'h3f0d606b;
            9'd20: result = 32'h3f0906e5;
            9'd21: result = 32'h3f04cfa1;
            9'd22: result = 32'h3f00b992;
            9'd23: result = 32'h3ef98764;
            9'd24: result = 32'h3ef1da07;
            9'd25: result = 32'h3eea6922;
            9'd26: result = 32'h3ee332d9;
            9'd27: result = 32'h3edc355d;
            9'd28: result = 32'h3ed56ef0;
            9'd29: result = 32'h3ecedde0;
            9'd30: result = 32'h3ec88088;
            9'd31: result = 32'h3ec25552;
            9'd32: result = 32'h3ebc5ab2;
            9'd33: result = 32'h3eb68f29;
            9'd34: result = 32'h3eb0f145;
            9'd35: result = 32'h3eab7f9f;
            9'd36: result = 32'h3ea638d9;
            9'd37: result = 32'h3ea11ba2;
            9'd38: result = 32'h3e9c26b4;
            9'd39: result = 32'h3e9758cf;
            9'd40: result = 32'h3e92b0c2;
            9'd41: result = 32'h3e8e2d61;
            9'd42: result = 32'h3e89cd8d;
            9'd43: result = 32'h3e85902d;
            9'd44: result = 32'h3e817431;
            9'd45: result = 32'h3e7af126;
            9'd46: result = 32'h3e7338a8;
            9'd47: result = 32'h3e6bbcfa;
            9'd48: result = 32'h3e647c3c;
            9'd49: result = 32'h3e5d749e;
            9'd50: result = 32'h3e56a45e;
            9'd51: result = 32'h3e5009c9;
            9'd52: result = 32'h3e49a337;
            9'd53: result = 32'h3e436f0f;
            9'd54: result = 32'h3e3d6bc4;
            9'd55: result = 32'h3e3797d4;
            9'd56: result = 32'h3e31f1cc;
            9'd57: result = 32'h3e2c7841;
            9'd58: result = 32'h3e2729d5;
            9'd59: result = 32'h3e220534;
            9'd60: result = 32'h3e1d0916;
            9'd61: result = 32'h3e18343a;
            9'd62: result = 32'h3e13856d;
            9'd63: result = 32'h3e0efb81;
            9'd64: result = 32'h3e0a9555;
            9'd65: result = 32'h3e0651cf;
            9'd66: result = 32'h3e022fdf;
            9'd67: result = 32'h3dfc5cf5;
            9'd68: result = 32'h3df49946;
            9'd69: result = 32'h3ded12be;
            9'd70: result = 32'h3de5c77c;
            9'd71: result = 32'h3ddeb5ad;
            9'd72: result = 32'h3dd7db8c;
            9'd73: result = 32'h3dd13764;
            9'd74: result = 32'h3dcac78b;
            9'd75: result = 32'h3dc48a64;
            9'd76: result = 32'h3dbe7e61;
            9'd77: result = 32'h3db8a1ff;
            9'd78: result = 32'h3db2f3c6;
            9'd79: result = 32'h3dad724b;
            9'd80: result = 32'h3da81c2e;
            9'd81: result = 32'h3da2f019;
            9'd82: result = 32'h3d9decc0;
            9'd83: result = 32'h3d9910e3;
            9'd84: result = 32'h3d945b4c;
            9'd85: result = 32'h3d8fcacc;
            9'd86: result = 32'h3d8b5e3f;
            9'd87: result = 32'h3d87148b;
            9'd88: result = 32'h3d82ec9c;
            9'd89: result = 32'h3d7dcad3;
            9'd90: result = 32'h3d75fbe2;
            9'd91: result = 32'h3d6e6a71;
            9'd92: result = 32'h3d67149c;
            9'd93: result = 32'h3d5ff88d;
            9'd94: result = 32'h3d59147e;
            9'd95: result = 32'h3d5266b5;
            9'd96: result = 32'h3d4bed86;
            9'd97: result = 32'h3d45a754;
            9'd98: result = 32'h3d3f928d;
            9'd99: result = 32'h3d39adac;
            9'd100: result = 32'h3d33f737;
            9'd101: result = 32'h3d2e6dc0;
            9'd102: result = 32'h3d290fe6;
            9'd103: result = 32'h3d23dc51;
            9'd104: result = 32'h3d1ed1b4;
            9'd105: result = 32'h3d19eecc;
            9'd106: result = 32'h3d153261;
            9'd107: result = 32'h3d109b43;
            9'd108: result = 32'h3d0c284c;
            9'd109: result = 32'h3d07d860;
            9'd110: result = 32'h3d03aa6c;
            9'd111: result = 32'h3cff3ac4;
            9'd112: result = 32'h3cf76081;
            9'd113: result = 32'h3cefc417;
            9'd114: result = 32'h3ce8639f;
            9'd115: result = 32'h3ce13d42;
            9'd116: result = 32'h3cda4f35;
            9'd117: result = 32'h3cd397bd;
            9'd118: result = 32'h3ccd152c;
            9'd119: result = 32'h3cc6c5e2;
            9'd120: result = 32'h3cc0a84a;
            9'd121: result = 32'h3cbabadd;
            9'd122: result = 32'h3cb4fc1f;
            9'd123: result = 32'h3caf6aa2;
            9'd124: result = 32'h3caa0500;
            9'd125: result = 32'h3ca4c9e1;
            9'd126: result = 32'h3c9fb7f4;
            9'd127: result = 32'h3c9acdf7;
            9'd128: result = 32'h3c960aae;
            9'd129: result = 32'h3c916ce8;
            9'd130: result = 32'h3c8cf37e;
            9'd131: result = 32'h3c889d52;
            9'd132: result = 32'h3c84694e;
            9'd133: result = 32'h3c805665;
            9'd134: result = 32'h3c78c724;
            9'd135: result = 32'h3c711fb2;
            9'd136: result = 32'h3c69b489;
            9'd137: result = 32'h3c6283ce;
            9'd138: result = 32'h3c5b8bb5;
            9'd139: result = 32'h3c54ca80;
            9'd140: result = 32'h3c4e3e7f;
            9'd141: result = 32'h3c47e60e;
            9'd142: result = 32'h3c41bf99;
            9'd143: result = 32'h3c3bc994;
            9'd144: result = 32'h3c360282;
            9'd145: result = 32'h3c3068f2;
            9'd146: result = 32'h3c2afb7d;
            9'd147: result = 32'h3c25b8c8;
            9'd148: result = 32'h3c209f82;
            9'd149: result = 32'h3c1bae65;
            9'd150: result = 32'h3c16e434;
            9'd151: result = 32'h3c123fbd;
            9'd152: result = 32'h3c0dbfd7;
            9'd153: result = 32'h3c096361;
            9'd154: result = 32'h3c052945;
            9'd155: result = 32'h3c011074;
            9'd156: result = 32'h3bfa2fd0;
            9'd157: result = 32'h3bf27d45;
            9'd158: result = 32'h3beb075a;
            9'd159: result = 32'h3be3cc32;
            9'd160: result = 32'h3bdcc9ff;
            9'd161: result = 32'h3bd5feff;
            9'd162: result = 32'h3bcf6980;
            9'd163: result = 32'h3bc907dd;
            9'd164: result = 32'h3bc2d87d;
            9'd165: result = 32'h3bbcd9d3;
            9'd166: result = 32'h3bb70a61;
            9'd167: result = 32'h3bb168b3;
            9'd168: result = 32'h3babf360;
            9'd169: result = 32'h3ba6a90b;
            9'd170: result = 32'h3ba18860;
            9'd171: result = 32'h3b9c9019;
            9'd172: result = 32'h3b97bef6;
            9'd173: result = 32'h3b9313c4;
            9'd174: result = 32'h3b8e8d58;
            9'd175: result = 32'h3b8a2a90;
            9'd176: result = 32'h3b85ea53;
            9'd177: result = 32'h3b81cb91;
            9'd178: result = 32'h3b7b9a86;
            9'd179: result = 32'h3b73dcd2;
            9'd180: result = 32'h3b6c5c17;
            9'd181: result = 32'h3b651673;
            9'd182: result = 32'h3b5e0a17;
            9'd183: result = 32'h3b57353e;
            9'd184: result = 32'h3b509633;
            9'd185: result = 32'h3b4a2b50;
            9'd186: result = 32'h3b43f2f8;
            9'd187: result = 32'h3b3deb9d;
            9'd188: result = 32'h3b3813bf;
            9'd189: result = 32'h3b3269e7;
            9'd190: result = 32'h3b2cecaa;
            9'd191: result = 32'h3b279aa9;
            9'd192: result = 32'h3b227290;
            9'd193: result = 32'h3b1d7314;
            9'd194: result = 32'h3b189af5;
            9'd195: result = 32'h3b13e8ff;
            9'd196: result = 32'h3b0f5c03;
            9'd197: result = 32'h3b0af2df;
            9'd198: result = 32'h3b06ac78;
            9'd199: result = 32'h3b0287be;
            9'd200: result = 32'h3afd074b;
            9'd201: result = 32'h3af53e5e;
            9'd202: result = 32'h3aedb2c1;
            9'd203: result = 32'h3ae66293;
            9'd204: result = 32'h3adf4bff;
            9'd205: result = 32'h3ad86d3e;
            9'd206: result = 32'h3ad1c49a;
            9'd207: result = 32'h3acb5069;
            9'd208: result = 32'h3ac50f0c;
            9'd209: result = 32'h3abefef5;
            9'd210: result = 32'h3ab91e9e;
            9'd211: result = 32'h3ab36c8f;
            9'd212: result = 32'h3aade75d;
            9'd213: result = 32'h3aa88da6;
            9'd214: result = 32'h3aa35e12;
            9'd215: result = 32'h3a9e5758;
            9'd216: result = 32'h3a997833;
            9'd217: result = 32'h3a94bf6e;
            9'd218: result = 32'h3a902bd9;
            9'd219: result = 32'h3a8bbc50;
            9'd220: result = 32'h3a876fb7;
            9'd221: result = 32'h3a8344fb;
            9'd222: result = 32'h3a7e7620;
            9'd223: result = 32'h3a76a1ea;
            9'd224: result = 32'h3a6f0b5d;
            9'd225: result = 32'h3a67b094;
            9'd226: result = 32'h3a608fb9;
            9'd227: result = 32'h3a59a703;
            9'd228: result = 32'h3a52f4b8;
            9'd229: result = 32'h3a4c772b;
            9'd230: result = 32'h3a462cbd;
            9'd231: result = 32'h3a4013db;
            9'd232: result = 32'h3a3a2aff;
            9'd233: result = 32'h3a3470af;
            9'd234: result = 32'h3a2ee37c;
            9'd235: result = 32'h3a298203;
            9'd236: result = 32'h3a244aeb;
            9'd237: result = 32'h3a1f3ce6;
            9'd238: result = 32'h3a1a56b2;
            9'd239: result = 32'h3a159714;
            9'd240: result = 32'h3a10fcdd;
            9'd241: result = 32'h3a0c86e6;
            9'd242: result = 32'h3a083411;
            9'd243: result = 32'h3a04034a;
            9'd244: result = 32'h39ffe709;
            9'd245: result = 32'h39f80779;
            9'd246: result = 32'h39f065ec;
            9'd247: result = 32'h39e9007a;
            9'd248: result = 32'h39e1d549;
            9'd249: result = 32'h39dae28f;
            9'd250: result = 32'h39d4268e;
            9'd251: result = 32'h39cd9f98;
            9'd252: result = 32'h39c74c0c;
            9'd253: result = 32'h39c12a53;
            9'd254: result = 32'h39bb38e6;
            9'd255: result = 32'h39b57648;
            9'd256: result = 32'h39afe108;
                default: result = 32'b0;
            endcase
        end
    end
endmodule
