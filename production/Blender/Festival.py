"""Lantern Festival prop kit. Build in a clean Blender 4.3 batch process."""
from pathlib import Path
import argparse
import sys

sys.dont_write_bytecode = True
sys.path.insert(0,str(Path(__file__).resolve().parent))
from Workshop import *

args=argparse.ArgumentParser()
args.add_argument('--draft',type=Path,help='Render half-resolution tests in this folder and omit exports.')
args.add_argument('--only',nargs='+',help='Choose specific draft renders.')
params=args.parse_args(sys.argv[sys.argv.index('--')+1:] if '--' in sys.argv else [])
if params.only and not params.draft:
    args.error('--only is supported in draft renders.')
scene=prepare_scene()

# The reflectance palette carries the warm side-light and rich sea-glass accents
# of the bus painting into each prop. All materials are self-contained.
jade=material('Kingfisher enamel','168784',.31,.17)
aqua=material('Verdigris edge','48BEAC',.33,.16)
petrol=material('Bottle green','135357',.39,.16)
navy=material('Deep teal recess','102F3D',.43)
ivory=material('Porcelain','FFF0C3',.4,.02)
linen=material('Undyed flax','F9CF94',.54)
brass=material('Brushed brass','EFA64A',.32,.64)
gold=material('Sunlit gold','FFD568',.29,.48,.14)
copper=material('Penny copper','BA5C31',.36,.52)
mahogany=material('Painted mahogany','843328',.48)
vermilion=material('Vermilion silk','DD3318',.61,.02,.24)
red=material('Lacquer','A71A1C',.43,.13)
shadow=material('Oxide','5A2022',.48)
flame=material('Candle core','FFE795',.5,0,2.9)
apricot=material('Amber lamp','FFB63F',.25,.18,.53)
glass=material('Sea glass','387183',.21,.26)
reflection=material('Frosted sky reflection','81BBBC',.24,.13)
glint=material('Window glint','CBF0DC',.27,.14)
charcoal=material('Tyre','2D2634',.71)
chassis=material('Blackened steel','201B27',.59,.19)
caramel=material('Saddle leather','CC7340',.49)
leather=material('Chestnut','743426',.56)
rose=material('Rose picnic weave','D64939',.82)
gingham=material('Red gingham','F18A60',.81)
wine=material('Crimson gingham','B92A2D',.8)
sun=material('Ticket stock','F29F41',.74)
print_ink=material('Midnight ink','174C52',.87)


def knot(loc, scale):
    x,y,z=loc
    drum(loc,scale,.82*scale,brass,'z',.09*scale,n=16)
    ring((x,y,z+.31*scale),scale,.13*scale,gold,n=18)
    ring((x,y,z-.31*scale),scale,.13*scale,gold,n=18)


def silk_lantern():
    coll=use_set('Lantern')
    group('Folded rice paper')
    # Each horizontal ridge has its own outward and inward facet. The warm
    # inner gradient is baked as separate material bands for FBX portability.
    steps=18
    segments=36
    paper=[material('Carmine rim','B51B13',.57,0,.21),material('Paprika','E62B10',.57,0,.32),
           material('Vermilion','FC4216',.57,0,.40),material('Tangerine','FF621A',.57,0,.48),
           material('Candlelight','FF851E',.57,0,.62)]
    def radius(t): return .128+.122*max(0,1-t*t)**.67
    verts=[];faces=[];indices=[]
    for j in range(steps*2+1):
        t=(j-steps)/steps
        r=radius(t) * (.98 if j%2 else 1.016)
        for i in range(segments):
            a=TAU*i/segments
            rr=r*(.986 if i%3==0 else 1)
            verts.append((rr*cos(a),rr*sin(a),.014+.219*t))
            if j<steps*2:
                k=(i+1)%segments
                l=j*segments
                faces.append((l+i,l+k,l+k+segments,l+i+segments))
                indices.append(max(0,min(4,round(4.15-abs(t)*4.5))))
    obj=poly(verts,faces,None,smooth=False)
    for m in paper:obj.data.materials.append(m)
    for p,idx in zip(obj.data.polygons,indices):
        p.material_index=idx
    # Brass thread follows the curve of each tier above and below the flame.
    for side in (-1,1):
        for gap,width in ((.787,.0033),(.847,.002)):
            ring((0,0,.014+side*.219*gap),radius(gap)*1.012,width,gold,n=36)
        for j in range(12):
            a=TAU*j/12
            path=[]
            for k in range(8):
                t=.808+.046*cos(TAU*k/7)
                u=a+.132*sin(TAU*k/7)
                path.append((radius(t)*1.02*cos(u),radius(t)*1.02*sin(u),.014+side*.219*t))
            tube(path,.0018,brass,(cos(a),sin(a),0),sides=4)
    group('Lacquered collars')
    for side in (-1,1):
        z=.014+.223*side
        drum((0,0,z),.153,.042,shadow,bevel=.006,n=32)
        drum((0,0,z+.002*side),.156,.025,red,bevel=.003,n=32)
        for offset in (-.014,.014):
            ring((0,0,z+offset),.154,.0045,gold,n=32)
        for i in range(18):
            a=i*TAU/18
            oval((.156*cos(a),.156*sin(a),z),(.0055,)*3,gold,n=8,bands=4)
        drum((0,0,z+.027*side),.108,.026,brass,bevel=.006,n=24)
    group('Carrying hoop')
    tube([(.097*cos(pi*i/20),0,.258+.123*sin(pi*i/20)) for i in range(21)],.007,brass,(0,1,0),sides=8)
    ring((0,0,.381),.018,.0045,red,'y',n=20)
    group('Candle crest')
    # A flame silhouette in a circular brass clasp. The aperture is lit
    # with an emissive enamel insert, readable even in the atlas thumbnails.
    drum((0,-.248,.014),.098,.016,copper,'y',.004,n=40)
    drum((0,-.259,.014),.09,.008,red,'y',.003,n=40)
    ring((0,-.264,.014),.095,.007,gold,'y',36)
    ring((0,-.267,.014),.079,.002,brass,'y',32)
    shape=[(-.003,-.058),(.02,-.055),(.04,-.043),(.048,-.022),(.045,-.005),(.032,.021),
           (.024,.001),(.019,.029),(-.004,.061),(-.003,.037),(-.018,.018),(-.024,-.003),
           (-.036,.008),(-.043,-.005),(-.045,-.023),(-.04,-.039),(-.024,-.053)]
    profile((0,-.268,.014),shape,.007,apricot)
    core=[(.0,-.053),(.015,-.048),(.022,-.032),(.016,-.016),(.003,.006),(-.002,-.011),
          (-.018,-.027),(-.019,-.041),(-.011,-.05)]
    profile((0,-.274,.014),core,.003,flame)
    for a in [j*TAU/8 for j in range(8)]:
        x,z=.122*cos(a),.122*sin(a)
        y=-(max(.025,radius(z/.219)**2-x*x))**.5
        oval((x,y,.014+z),(.009,.006,.021),gold,(0,pi/2-a,0),n=10,bands=5)
    group('Knotted tassel')
    drum((0,0,-.261),.006,.064,red,n=10)
    oval((0,0,-.275),(.022,.022,.023),jade)
    knot((0,0,-.301),.024)
    drum((0,0,-.357),.041,.098,vermilion,n=20,end=.02)
    for i in range(15):
        a=i*TAU/15
        x,y=cos(a),sin(a)
        tube([(.021*x,.021*y,-.31),(.026*x,.026*y,-.336),(.036*x+.003,.036*y,-.382),
              (.042*x+.004,.042*y,-.418+.01*sin(7*a))],.0045,rose if i%3 else red,normal=(x,y,0),sides=5)
    finish(coll)
    return coll


def picnic():
    coll=use_set('Blanket')
    group('Linen roll')
    radius=.159
    drum((0,0,0),radius,.92,rose,'x',.014,32)
    for sign in (-1,1):
        drum((.458*sign,0,0),.151,.012,linen,'x',.003,30)
        path=[]
        for i in range(57):
            f=i/56
            a=f*4.7*pi
            r=.004+f*.132
            path.append((.465*sign,r*cos(a),r*sin(a)))
        tube(path,.0115,rose,(1,0,0),sides=6)
    group('Woven checks')
    stripes=28
    for i in range(14):
        for j in range(stripes):
            a,b=TAU*j/stripes,TAU*(j+1)/stripes
            x,y=-.446+i*.892/14,-.446+(i+1)*.892/14
            r=.1625
            pts=[(x,r*cos(a),r*sin(a)),(x,r*cos(b),r*sin(b)),(y,r*cos(b),r*sin(b)),(y,r*cos(a),r*sin(a))]
            poly(pts,[(0,1,2,3)],(wine,gingham,ivory)[i%2+j%2],smooth=False)
    for x in (-.44,-.425,.425,.44):
        drum((x,0,0),.163,.008,ivory,'x',n=32)
    group('Leather binding')
    for x in (-.263,.263):
        drum((x,0,0),.171,.066,leather,'x',.003,n=32)
        for side in (-1,1):
            ring((x+side*.021,0,0),.171,.0025,caramel,'x',n=32,sides=4)
        panel((x,-.175,0),.087,.095,.014,.014,gold)
        panel((x,-.184,0),.063,.072,.01,.009,leather)
        box((x,-.192,.005),(.069,.012,.013),gold,.004)
        drum((x,-.176,-.031),.008,.032,brass,'y',n=12)
        box((x,0,.175),(.077,.092,.024),brass,.008)
    tube([(.264*cos(pi*i/22),0,.181+.096*sin(pi*i/22)) for i in range(23)],.019,leather,(0,1,0),sides=8)
    finish(coll)
    return coll


def stub():
    coll=use_set('Ticket')
    group('Scalloped stock')
    path=[]
    for sign in (1,-1):
        path.append((sign*.121,-sign*.066))
        path.append((sign*.13,-sign*.057))
        for i in range(13):
            a=pi*i/12
            path.append((sign*(.13-.012*sin(a)),sign*(-.012*cos(a))))
        path.append((sign*.13,sign*.057))
        path.append((sign*.121,sign*.066))
    profile((0,0,0),path,.004,sun,'z')
    group('Foil frame')
    panel((-.028,0,.0027),.168,.115,.001,.008,print_ink,'z')
    panel((-.028,0,.0035),.162,.109,.001,.006,ivory,'z')
    panel((.086,0,.003),.038,.095,.001,.004,red,'z')
    for i in range(9):
        panel((.086,(i-4)*.009,.004),.026,.004 if i%3 else .002,.001,.0005,linen,'z',n=1)
    for i in range(11):
        drum((.061,(i-5)*.012,.0027),.0019,.002,ivory,n=8)
    group('Sun seal')
    drum((-.028,0,.005),.042,.002,red,n=36)
    ring((-.028,0,.006),.038,.0016,gold,n=36)
    points=[]
    for i in range(10):
        t=(i/10+.25)*TAU
        r=.031 if i%2==0 else .014
        points.append((r*cos(t),r*sin(t)))
    profile((-.028,0,.007),points,.001,gold,'z')
    for side in [-1,1]:
        for i in [-1,0,1]:
            panel((-.028+side*.06,i*.012,.005),.024 if i==0 else .016,.005,.001,.002,print_ink,'z',n=3)
    finish(coll)
    return coll


lantern=silk_lantern()
blanket=picnic()
ticket=stub()

def wheel(cx, sign):
    z=.46
    y=sign
    group(('Fore' if cx>0 else 'Aft') + (' port wheel' if sign<0 else ' starboard wheel'))
    drum((cx,y*.991,z),.454,.245,charcoal,'y',.078,n=36)
    ring((cx,y*1.108,z),.353,.018,chassis,'y',n=36,sides=5)
    drum((cx,y*1.11,z),.333,.035,ivory,'y',.012,n=36)
    drum((cx,y*1.135,z),.271,.036,petrol,'y',.012,n=36)
    ring((cx,y*1.158,z),.248,.023,brass,'y',n=32,sides=8)
    drum((cx,y*1.162,z),.204,.05,jade,'y',.013,n=28)
    for a in [i*TAU/6 for i in range(6)]:
        drum((cx+.167*cos(a),y*1.199,z+.167*sin(a)),.019,.025,gold,'y',n=6)
    oval((cx,y*1.177,z),(.124,.082,.124),brass,n=20)
    ring((cx,y*1.244,z),.059,.008,gold,'y',n=20)
    # Layered splash guard follows the tyre, leaving the lower tread proud.
    group('Wheel arches')
    for radius,width,m,dy in ((.493,.076,petrol,1.074),(.501,.050,aqua,1.117),(.545,.014,brass,1.138)):
        pts=[(cx+radius*cos(i*pi/24),y*dy,z+radius*sin(i*pi/24)) for i in range(25)]
        tube(pts,width,m,sides=7)


def glazed(axis, center, w,h, gasket=brass):
    x,y,z=center
    normal=1 if axis=='x' else (1 if y>0 else -1)
    def pos(d,u=0,v=0):
        if axis=='x': return (x+normal*d,y+u,z+v)
        return (x+u,y+normal*d,z+v)
    group('Window casings')
    panel(pos(0),w,h,.046,.139,gasket,axis,n=5)
    panel(pos(.028),w-.045,h-.046,.018,.119,navy,axis)
    group('Glazing')
    panel(pos(.037),w-.096,h-.095,.015,.105,glass,axis,n=5)
    # Interior reveals and sky streaks at two widths.
    panel(pos(.046,0,-h*.228),w-.147,.245,.007,.064,petrol,axis)
    panel(pos(.050,0,-h*.255),w-.203,.125,.007,.048,navy,axis)
    for shift,size,m in [(-w*.131,.085,reflection),(-w*.131+.083,.027,glint)]:
        top=h*.381
        low=-h*.054
        travel=.13
        pts=[(shift-size*.5,low),(shift+size*.5,low),(shift+size*.5+travel,top),(shift-size*.5+travel,top)]
        profile(pos(.051),pts,.004,m,axis)
    if axis=='y':
        panel(pos(.055,0,h*.22),w-.047,.027,.012,.009,brass,axis,n=2)
    else:
        for k in (-1,1):
            panel(pos(.052,k*w*.37,-.087),.033,.21,.01,.009,reflection,axis,n=2)
        tube([pos(.067,-.125,-.34),pos(.067,.104,-.17)],.012,navy,(1,0,0),sides=5)
        tube([pos(.069,.029,-.258),pos(.069,.23,-.047)],.016,navy,(1,0,0),sides=5)


def case(x,y,z,w,d,h,body_color):
    group('Leather cases')
    box((x,y,z),(w,d,h),body_color,.068,segments=4)
    box((x,y,z+.073),(w+.013,d+.012,.041),leather,.016,segments=2)
    for sign in [-1,1]:
        xs=x+sign*w*.30
        box((xs,y,z),(.072,d+.027,h+.018),leather,.02,segments=2)
        for sy in [-1,1]:
            panel((xs,y+sy*(d*.5+.026),z),.093,.085,.025,.016,brass)
            panel((xs,y+sy*(d*.5+.044),z),.054,.047,.015,.011,leather)
    tube([(x+w*.152*cos(pi*i/10),y,z+h*.5+.071*sin(pi*i/10)) for i in range(11)],.019,leather)


def emblem(x,y,z,m):
    group('Flower crest')
    sign=1 if y>0 else -1
    drum((x,y,z),.198,.035,petrol,'y',.01,n=32)
    ring((x,y+.02*sign,z),.194,.014,brass,'y',n=32)
    for i in range(7):
        t=TAU*i/7
        oval((x+.091*sin(t),y+.034*sign,z+.091*cos(t)),(.033,.018,.059),ivory,(0,t,0),n=10,bands=5)
    drum((x,y+.053*sign,z),.055,.026,m,'y',n=20)
    for s in [-1,1]:
        for dy in [-1,0,1]:
            w=.344 if dy==0 else .204
            panel((x+s*(.228+w/2),y,z+dy*.05),w,.026,.013,.011,brass,'y',n=2)


def bus():
    coll=use_set('Bus')
    group('Running boards')
    box((0,0,.426),(4.46,1.904,.26),chassis,.128,segments=4)
    box((0,0,.528),(4.74,2.068,.195),petrol,.092,segments=4)
    group('Carriage')
    box((0,0,1.018),(4.688,2.104,1.17),jade,.207,segments=6)
    box((-.017,0,1.971),(4.555,2.037,1.226),ivory,.221,segments=6)
    group('Copper belt')
    box((.0,0,1.406),(4.711,2.133,.118),ivory,.056)
    box((.0,0,1.344),(4.725,2.144,.036),brass,.017,segments=2)
    box((.0,0,1.481),(4.653,2.103,.045),copper,.021,segments=2)
    group('Roof canopy')
    box((0,0,2.496),(4.676,2.118,.249),jade,.119,segments=5)
    box((0,0,2.453),(4.69,2.128,.093),brass,.045,segments=3)
    box((0,0,2.529),(4.722,2.157,.096),ivory,.047)
    box((0,0,2.57),(4.58,2.048,.264),aqua,.128,segments=4)

    for s in [-1,1]:
        for cx in (-1.496,1.447):
            wheel(cx,s)
        for i in range(4):
            px=(-1.696,-.872,.784,1.613)[i]
            glazed('y',(px,1.023*s,1.948),.772,.832)
        # A split door ahead of the wheel well.
        group('Boarding doors')
        panel((-.048,1.041*s,1.476),.852,1.734,.066,.129,petrol,n=5)
        panel((-.048,1.102*s,1.465),.798,1.677,.061,.107,ivory,n=4)
        panel((-.048,1.144*s,1.184),.72,.416,.031,.045,jade)
        panel((-.048,1.137*s,1.952),.707,.783,.036,.082,brass)
        for col in [-1,1]:
            xx=-.048+.166*col
            panel((xx,1.161*s,1.952),.299,.720,.033,.065,navy)
            panel((xx,1.177*s,1.952),.235,.662,.015,.045,glass)
            profile((xx,1.188*s,1.965),[(-.091,-.194),(-.034,-.194),(.077,.275),(.013,.275)],.012,reflection)
        box((-.048,1.181*s,1.536),(.028,.025,1.67),copper,.011,segments=2)
        panel((.244,1.193*s,1.337),.029,.219,.037,.012,gold)
        for offset in (-.165,.165):
            panel((-.048+offset,1.14*s,.847),.282,.241,.036,.033,jade)
        box((-.048,1.16*s,.613),(.899,.207,.062),brass,.031,segments=3)
        box((-.048,1.18*s,.566),(.836,.13,.046),petrol,.021,segments=3)

        for k in range(4):
            panel((-2.12,1.046*s,1.165-.075*k),.221,.036,.028,.016,navy,n=2)
        emblem(.842,s*1.065,1.022,gold)
        for k in [-1,1]:
            panel((k*.443,s*1.061,.624),.853,.047,.017,.016,aqua,n=2)
        for k in range(9):
            drum((-1.99+k*.383,s*1.073,1.344),.014,.011,gold,'y',n=7)
        group('Side mirrors')
        tube([(2.04,1.021*s,2.364),(2.157,1.23*s,2.325),(2.266,1.243*s,2.12)],.025,brass)
        panel((2.274,s*1.245,2.051),.188,.293,.100,.079,petrol,'x')
        panel((2.223,s*1.245,2.051),.163,.267,.027,.068,reflection,'x')
        panel((2.33,s*1.245,2.051),.161,.265,.029,.067,aqua,'x')

        # Each pair of sidelights sits outboard of a divided windscreen.
        glazed('x',(2.276,s*.457,1.946),.846,.852,copper)
        group('Headlights')
        loc=s*.704
        drum((2.341,loc,1.015),.209,.134,petrol,'x',.03,n=28)
        drum((2.407,loc,1.015),.182,.096,brass,'x',.024,n=28)
        ring((2.456,loc,1.015),.135,.017,gold,'x',n=24)
        oval((2.446,loc,1.015),(.069,.126,.126),flame,n=16)
        drum((2.392,s*.779,.773),.057,.056,copper,'x',.01,n=16)
        drum((2.427,s*.779,.773),.042,.042,apricot,'x',.01,n=16)
        group('Tail lights')
        panel((-2.29,s*.433,1.944),.723,.747,.032,.117,navy,'x')
        panel((-2.318,s*.433,1.944),.654,.676,.022,.097,glass,'x')
        panel((-2.357,s*.815,.889),.147,.32,.045,.071,brass,'x')
        for k,mat in [(-1,apricot),(1,red)]:
            drum((-2.389,s*.815,.889+.075*k),.054,.051,mat,'x',n=12)

    group('Front apron')
    panel((2.351,0,.884),.885,.399,.05,.174,brass,'x',n=6)
    panel((2.388,0,.884),.788,.32,.04,.132,navy,'x',n=5)
    for i in range(-2,3):
        panel((2.412,0,.884+.056*i),.692-.031*(i**2),.024,.027,.011,brass,'x',n=2)
    for s in [-1,1]:
        panel((2.36,s*.373,1.204),.486,.032,.031,.015,gold,'x')
        panel((2.36,s*.277,1.155),.329,.021,.031,.01,gold,'x')
    drum((2.375,0,1.201),.142,.069,brass,'x',n=30)
    drum((2.416,0,1.201),.112,.044,red,'x',n=30)
    points=[((.09 if i%2==0 else .042)*cos(TAU*(.25+i/10)),(.09 if i%2==0 else .042)*sin(TAU*(.25+i/10))) for i in range(10)]
    profile((2.445,0,1.201),points,.024,gold,'x')
    for s in [-1,1]:
        box((s*2.344,0,.545),(.223,2.135,.174),copper,.084,segments=4)
        box((s*2.404,0,.591),(.143,2.001,.106),gold,.051,segments=3)
        for sy in [-1,1]:
            box((s*2.454,sy*.615,.545),(.073,.172,.212),petrol,.035,segments=3)
    group('Roof sign')
    panel((2.31,0,2.555),.835,.254,.13,.118,copper,'x',n=6)
    panel((2.379,0,2.555),.764,.188,.025,.086,petrol,'x',n=5)
    for i in [-1,0,1]:
        drum((2.398,i*.221,2.553),.051,.028,flame,'x',n=14)
    for s in [-1,1]:
        panel((2.29,s*.755,2.52),.17,.081,.123,.04,copper,'x')
        panel((2.357,s*.755,2.52),.132,.051,.03,.02,apricot,'x')

    group('Luggage rack')
    for t in [-1,1]:
        box((-.348,t*.684,2.779),(3.259,.058,.107),caramel,.025,segments=2)
        for i in range(4):
            box((-1.852+i*1.002,t*.684,2.785),(.067,.091,.211),brass,.023,segments=2)
        box((-.348,t*.684,2.891),(3.266,.051,.048),brass,.022,segments=2)
    for i in range(8):
        box((-1.818+i*.424,0,2.739),(.157,1.362,.046),leather,.021,segments=2)
    case(-1.357,-.22,2.978,.861,.715,.428,caramel)
    case(-.481,-.26,2.951,.817,.625,.373,red)
    case(-.921,-.19,3.286,1.026,.58,.235,petrol)
    group('Picnic roll')
    duplicate(blanket,(.589,-.215,2.944),1.16)
    # Compact pendant lamps are optimized for the silhouette of the bus.
    group('Festival pendants')
    for side in [-1,1]:
        for x in [-1.281,1.194]:
            tube([(x,1.012*side,2.444),(x,1.248*side,2.422),(x,1.248*side,2.342)],.018,brass,(1,0,0))
            drum((x,side*1.248,2.176),.139,.19,vermilion,n=20)
            oval((x,side*1.248,2.176),(.161,.161,.158),vermilion,n=20,bands=10)
            for k in [-1,1]:
                drum((x,side*1.248,2.176+k*.147),.092,.037,brass,n=18)
                ring((x,side*1.248,2.176+k*.104),.124,.009,gold,n=20,sides=5)
            drum((x,side*1.248,1.989),.021,.082,red,n=12)
            drum((x,side*1.248,1.927),.029,.083,vermilion,n=12,end=.013)
            for j in [-1,0,1]:
                ring((x,side*1.248,2.176+.04*j),.159-.006*j*j,.003,red,n=20,sides=4)
    finish(coll)
    return coll


coach=bus()
settings={'Bus':((4.6,-9.6,3.1),(960,600),.07),
          'Lantern':((.11,-1,.12),(512,768),-.48),
          'Blanket':((.51,-1,.38),(640,384),-.1),
          'Ticket':((.14,-.36,1),(640,384),-.18)}
for name in params.only or list(settings):
    if name not in bpy.data.collections: continue
    coll=bpy.data.collections[name]
    direction,resolution,compensation=settings[name]
    if not params.draft:export(coll)
    if params.draft:resolution=tuple(int(v*.62) for v in resolution)
    render(coll,direction,resolution,8 if params.draft else 84,params.draft or SPRITES,compensation)
if not params.draft:
    for name,xyz in [('Lantern',(3.1,0,2.05)),('Blanket',(3.1,0,1.15)),('Ticket',(3.1,0,.4))]:
        for obj in bpy.data.collections[name].objects:
            obj.location+=Vector(xyz)
    # Keep a lit display in the source file. The exchange files only contain each mesh group.
    focus=Vector((.35,0,1.64))
    hero=bpy.data.cameras.new('Festival collection')
    hero.type='ORTHO'
    hero.ortho_scale=7.8
    cam=bpy.data.objects.new(hero.name,hero)
    scene.collection.objects.link(cam)
    cam.location=focus+Vector((4,-13,3.7))
    cam.rotation_euler=(focus-cam.location).to_track_quat('-Z','Y').to_euler()
    scene.camera=cam
    scene.render.resolution_x=1440
    scene.render.resolution_y=900
    scene.view_settings.exposure=0
    set_light('Dawn',focus,(-4,-5,7),(1,.86,.64),850,5)
    set_light('Blue air',focus,(5,-2,4),(.74,.86,1),420,4)
    set_light('Rim',focus,(-1,4.3,6),(1,.75,.35),880,4)
    for screen in bpy.data.screens:
        for area in screen.areas:
            if area.type=='VIEW_3D':
                area.spaces.active.shading.color_type='MATERIAL'
                area.spaces.active.region_3d.view_perspective='CAMERA'
                area.spaces.active.overlay.show_overlays=False
    select(list(bpy.data.collections['Bus'].objects))
    bpy.ops.outliner.orphans_purge(do_local_ids=True,do_linked_ids=True,do_recursive=True)
    bpy.ops.wm.save_as_mainfile(filepath=str(BASE/'Blender'/'Festival.blend'),compress=True)
