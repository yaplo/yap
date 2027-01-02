

use "lib/mem.yap"
use "lib/chunk.yap"
use "lib/float.yap"
use "lib/arena.yap"

fn Str::Len(str)
{
    put len = 0;
    lab loop;
        jump done ~ (str.len) == 0;

        put len = len + 1;

        jump loop;
    lab done;
    return len;
}

fn Str::Cmp(a, b)
{
    lab loop;
        jump unequal ~ (a.0) != (b.0);

        jump equal   ~ (a.0) == 0;

        put a = a : 1;
        put b = b : 1;
    jump loop;

    lab equal;
    return Bool::TRUE;

    lab unequal;
    return Bool::FALSE;
}

fn Str::Copy(str)
{
    put len = Str::Len(str)+1;
    put new = Chunk::New(len);
    Mem::Cpy(new, str, len);
    return new;
}
fn Str::ArCopy(ar, str)
{
    put len = Str::Len(str)+1;
    put new = Arena::New(ar, len);
    Mem::Cpy(new, str, len);
    return new;
}



fn Str::FromIntBase(numb, base)
{
    static 256 ~ buffer;
    put buffer.255 = '\0';

    put i = 255;

    put number_chars = "0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZ";

    lab loop;
        put i        = i - 1;
        put buffer.i = number_chars.(numb % base);
        put numb     = numb / base;
    jump loop ~ numb;

    return buffer : i;
}

fn Str::FromSignedBase(numb, base)
{
    jump positive ~ Mem::GetBitBE(numb, 0) ^ 1;

    put numb   = 0 - numb;
    put buffer = Str::FromIntBase(numb, base) - 8;
    put buffer.0 = '-';
    return buffer;

    lab positive;
    return Str::FromIntBase(numb, base);
}

fn Str::ToIntBase(str, base)
{
    // supports digits: 0-9, A-Z, a-z
    put numb = 0;

    lab loop;
        put char = str . 0;
        put str  = str : 1;
        jump done ~ char == '\0';

        jump numeral ~ (char - '0') < (('9' - '0') + 1);
        jump upper   ~ (char - 'A') < (('Z' - 'A') + 1);
        jump lower   ~ (char - 'a') < (('z' - 'a') + 1);

        jump loop;

    lab numeral; put digit = (char - '0')     ; jump final;
    lab upper  ; put digit = (char - 'A') + 10; jump final;
    lab lower  ; put digit = (char - 'a') + 10; jump final;

    lab final;
        put numb = (numb * base) + digit;
        jump loop;

    lab done;

    return numb;
}

fn Str::ToInt  (str) { return Str::ToIntBase  (str, 10); }
fn Str::FromInt(int) { return Str::FromIntBase(int, 10); }

fn Str::ToSigned(str)
{
    put numb = 0;

    put sign = 1;

    put char = str.0;

    jump positive ~ char != '-';
        put sign = 0 - 1;
        put str = str : 1;

    lab positive;
    return Str::ToInt(str) * sign;
}

fn Str::ToBytes(bstr, qstr)
{
    Mem::ToBytes(
        bstr, 
        qstr,
        Str::Len(qstr),
    );
}


fn Str::Diff(alpha, omega)
{
    put i = 0;
    lab loop;
        jump done ~ (alpha.i) != (omega.i);
        jump done ~ (alpha.i) == 0;

        put i = i + 1;
        jump loop;
    lab done;

    return ((alpha.i) - (omega.i));
}

fn Str::Token(buffer, delim)
{
    put i = 0;
    lab loop;
        put char = buffer.i;
        jump done ~ char == delim;

        put i = i + 1;
        jump loop;
    lab done;

    put buffer.i = '\0';
    return buffer : (i + 1);
}



fn Str::IsDigit(char)
{
    return (('0' - 1) < char) & 
           (('9' + 1) > char);
}
fn Str::IsAlpha(char)
{
    return 
        (
            (('a' - 1) < char) & 
            (('z' + 1) > char) 
        ) | (
            (('A' - 1) < char) & 
            (('Z' + 1) > char)
        );
}

fn Str::IsNumber(str)
{
    put i = 0;
    put flag = Bool::TRUE;

    lab loop;
        put char = str.i;
        jump done ~ char == '\0';
        put flag = flag & Str::IsDigit(char);
        put i = i + 1;
        jump loop;
    lab done;

    return flag;
}



fn weak Str::Format(buffer, pattern, args)
{
    lab loop;
        put char = pattern.0; put pattern = pattern : 1;

        jump done    ~ char == 0;
        jump special ~ char == '%';

        put buffer.0 = char;
        put buffer = buffer : 1;
        jump loop;

    lab special;
        put char = pattern.0; put pattern = pattern : 1;

        jump perc   ~ char == '%';
        jump digits ~ char == 'd';
        jump signed ~ char == 'D';
        jump char   ~ char == 'c';
        jump binary ~ char == 'b';
        jump string ~ char == 's';
        jump float  ~ char == 'f';
        jump loop;

    lab perc;
        put buffer.0 = char;
        put buffer = buffer : 1;
        jump loop;

    lab digits;
        put subbuffer = Str::FromIntBase(args.0, 10);
        put args = args : 1;
        jump handle_subbuffer;

    lab signed;
        put subbuffer = Str::FromSignedBase(args.0, 10);
        put args = args : 1;
        jump handle_subbuffer;

    lab binary;
        put subbuffer = Str::FromIntBase(args.0, 2);
        put args = args : 1;
        jump handle_subbuffer;

    lab string;
        put subbuffer = args.0;
        put args = args : 1;
        jump handle_subbuffer;

    lab float;
        // TODO: implemented dynamic digits
        put subbuffer = Float::ToStr(args.0, 6);
        put args = args : 1;
        jump handle_subbuffer;

    lab handle_subbuffer;
        put len = Str::Len(subbuffer);
        Mem::CpyF(buffer, subbuffer, len);
        put buffer = buffer : len;

        jump loop;

    lab char;
        put buffer.0 = args.0;
        put args   = args   : 1;
        put buffer = buffer : 1;
        jump loop;

    lab done;
        put buffer.0 = 0;

        return buffer;
}


